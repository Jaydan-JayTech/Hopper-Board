import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum BoardMode { corridor, door }

/// Board's own settings, kept on this computer only (never in the stats folder).
/// Listeners hear about every save, so the Design switch changes straight away.
class BoardSettings extends ChangeNotifier {
  BoardSettings._(this._file);

  /// Settings that are never saved (for tests and previews).
  @visibleForTesting
  BoardSettings.memory() : _file = null;

  final File? _file;

  /// 'classic' or 'pro', the same setting as main Hopper's
  /// Settings › Look & sound › Design.
  String design = defaultDesign;
  static const defaultDesign = 'classic';
  bool get pro => design == 'pro';

  // What the screen shows
  BoardMode mode = BoardMode.corridor;
  String doorRoom = '';
  Set<String> hiddenRooms = {}; // corridor: new rooms appear by themselves
  String heading = 'MEDIA DEPARTMENT · GROUND FLOOR';
  bool showProgress = true;
  bool showBookings = true;
  bool showNotices = true;
  List<String> notices = [];

  // Screen care
  bool darkAtNight = false;
  int nightFrom = 18; // hour
  int nightTo = 8;
  bool reduceMotion = false;

  // Computer
  String statsFolder = '';
  bool startAtLogin = true;
  bool autoUpdate = true; // overnight, 2–5 am
  bool undoBadUpdate = true;
  bool betaUpdates = false;
  bool showWhatsNew = true;
  String lastRunVersion = '';

  // Staff PIN (PBKDF2-SHA256)
  String pinSalt = '';
  String pinHash = '';
  int pinIterations = 120000;
  int pinFails = 0;
  DateTime? pinLockedUntil;

  static const maxNotices = 10;

  bool get hasPin => pinHash.isNotEmpty;

  /// Written once a version has run for a minute, so "Undo a bad update"
  /// knows the new version started properly.
  String startedMarker(String version) => p.join(_file?.parent.path ?? Directory.systemTemp.path, 'started_$version.ok');

  /// The screen can run once it knows where the stats folder is and a PIN is set.
  bool get isSetUp => hasPin && statsFolder.isNotEmpty;

  bool inNightHours(DateTime now) {
    if (!darkAtNight || nightFrom == nightTo) return false;
    final h = now.hour;
    return nightFrom < nightTo ? (h >= nightFrom && h < nightTo) : (h >= nightFrom || h < nightTo);
  }

  static Future<BoardSettings> load() async {
    final dir = await getApplicationSupportDirectory();
    final s = BoardSettings._(File(p.join(dir.path, 'board_settings.json')));
    try {
      final f = s._file!;
      if (await f.exists() && await f.length() < 256 * 1024) {
        s._fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
      }
    } catch (_) {
      // A broken settings file just means starting with defaults.
    }
    return s;
  }

  void _fromJson(Map<String, dynamic> j) {
    design = j['design'] == 'pro' ? 'pro' : (j['design'] == 'classic' ? 'classic' : defaultDesign);
    mode = j['mode'] == 'door' ? BoardMode.door : BoardMode.corridor;
    doorRoom = '${j['doorRoom'] ?? ''}';
    hiddenRooms = {for (final r in (j['hiddenRooms'] as List? ?? [])) '$r'};
    heading = '${j['heading'] ?? heading}';
    showProgress = j['showProgress'] != false;
    showBookings = j['showBookings'] != false;
    showNotices = j['showNotices'] != false;
    notices = [for (final n in (j['notices'] as List? ?? [])) '$n'].take(maxNotices).toList();
    darkAtNight = j['darkAtNight'] == true;
    nightFrom = ((j['nightFrom'] as num?)?.toInt() ?? 18).clamp(0, 23);
    nightTo = ((j['nightTo'] as num?)?.toInt() ?? 8).clamp(0, 23);
    reduceMotion = j['reduceMotion'] == true;
    statsFolder = '${j['statsFolder'] ?? ''}';
    startAtLogin = j['startAtLogin'] != false;
    autoUpdate = j['autoUpdate'] != false;
    undoBadUpdate = j['undoBadUpdate'] != false;
    betaUpdates = j['betaUpdates'] == true;
    showWhatsNew = j['showWhatsNew'] != false;
    lastRunVersion = '${j['lastRunVersion'] ?? ''}';
    pinSalt = '${j['pinSalt'] ?? ''}';
    pinHash = '${j['pinHash'] ?? ''}';
    pinIterations = (j['pinIterations'] as num?)?.toInt() ?? 120000;
    pinFails = (j['pinFails'] as num?)?.toInt() ?? 0;
    pinLockedUntil = DateTime.tryParse('${j['pinLockedUntil'] ?? ''}');
  }

  Map<String, dynamic> toJson() => {
        'design': design,
        'mode': mode.name,
        'doorRoom': doorRoom,
        'hiddenRooms': hiddenRooms.toList()..sort(),
        'heading': heading,
        'showProgress': showProgress,
        'showBookings': showBookings,
        'showNotices': showNotices,
        'notices': notices,
        'darkAtNight': darkAtNight,
        'nightFrom': nightFrom,
        'nightTo': nightTo,
        'reduceMotion': reduceMotion,
        'statsFolder': statsFolder,
        'startAtLogin': startAtLogin,
        'autoUpdate': autoUpdate,
        'undoBadUpdate': undoBadUpdate,
        'betaUpdates': betaUpdates,
        'showWhatsNew': showWhatsNew,
        'lastRunVersion': lastRunVersion,
        'pinSalt': pinSalt,
        'pinHash': pinHash,
        'pinIterations': pinIterations,
        'pinFails': pinFails,
        'pinLockedUntil': pinLockedUntil?.toIso8601String(),
      };

  /// Atomic write (temp file + rename), the same as Hopper.
  Future<void> save() async {
    notifyListeners();
    final f = _file;
    if (f == null) return;
    try {
      await f.parent.create(recursive: true);
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(const JsonEncoder.withIndent('  ').convert(toJson()));
      await tmp.rename(f.path);
    } catch (_) {}
  }

  // ---- Staff PIN ----

  Future<void> setPin(String pin) async {
    final rng = Random.secure();
    final salt = List<int>.generate(16, (_) => rng.nextInt(256));
    pinSalt = base64Encode(salt);
    pinIterations = 120000;
    pinHash = base64Encode(await _hashOffThread(pin, salt, pinIterations));
    pinFails = 0;
    pinLockedUntil = null;
    await save();
  }

  /// How long until another try is allowed, or null if not locked.
  Duration? lockedFor(DateTime now) {
    final until = pinLockedUntil;
    if (until == null || !until.isAfter(now)) return null;
    return until.difference(now);
  }

  /// Checks a PIN. Locks for 5 minutes after 5 wrong tries.
  Future<PinResult> checkPin(String pin) async {
    final now = DateTime.now();
    if (lockedFor(now) != null) return PinResult.locked;
    if (!hasPin) return PinResult.ok;
    final hash = await _hashOffThread(pin, base64Decode(pinSalt), pinIterations);
    if (_sameBytes(hash, base64Decode(pinHash))) {
      pinFails = 0;
      pinLockedUntil = null;
      await save();
      return PinResult.ok;
    }
    pinFails++;
    if (pinFails >= 5) {
      pinFails = 0;
      pinLockedUntil = now.add(const Duration(minutes: 5));
      await save();
      return PinResult.locked;
    }
    await save();
    return PinResult.wrong;
  }

  int get triesLeft => 5 - pinFails;
}

enum PinResult { ok, wrong, locked }

bool _sameBytes(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}

/// Hashing takes a moment, so it runs off the screen's thread.
Future<List<int>> _hashOffThread(String pin, List<int> salt, int iterations) {
  final pw = utf8.encode(pin);
  final sl = List<int>.from(salt);
  return Isolate.run(() => pbkdf2(pw, sl, iterations, 32));
}

/// PBKDF2 with HMAC-SHA256.
List<int> pbkdf2(List<int> password, List<int> salt, int iterations, int length) {
  final hmac = Hmac(sha256, password);
  final out = <int>[];
  var block = 1;
  while (out.length < length) {
    final first = [...salt, (block >> 24) & 0xff, (block >> 16) & 0xff, (block >> 8) & 0xff, block & 0xff];
    var u = hmac.convert(first).bytes;
    final t = List<int>.from(u);
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var k = 0; k < t.length; k++) {
        t[k] ^= u[k];
      }
    }
    out.addAll(t);
    block++;
  }
  return out.sublist(0, length);
}
