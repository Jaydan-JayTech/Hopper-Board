import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// One room computer's live status, as Hopper writes it to
/// `<stats folder>/rooms/<room>.json`.
///
/// Privacy: the shoot `code` is never read, and `detail` is kept only so
/// [timeLeftFromDetail] can pull the time left out of it. It is never shown.
class RoomStatusData {
  RoomStatusData({
    required this.room,
    required this.state,
    required this.updated,
    this.progress = 0,
    this.detail = '',
    this.onAir = false,
    this.onAirSince,
    this.bookings,
    this.roomType = '',
  });

  final String room;
  final String state; // idle, in use, copying, finished
  final DateTime updated;
  final double progress;
  final String detail;

  // Added in Hopper 1.9. Older Hopper leaves these out.
  final bool onAir;
  final DateTime? onAirSince;
  final String? bookings;
  final String roomType;

  static RoomStatusData? fromJson(Map<String, dynamic> j) {
    try {
      final room = '${j['room'] ?? ''}'.trim();
      if (room.isEmpty) return null;
      final since = j['onAirSince'];
      return RoomStatusData(
        room: room,
        state: '${j['state'] ?? 'idle'}',
        updated: DateTime.parse('${j['updated']}'),
        progress: ((j['progress'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0).toDouble(),
        detail: '${j['detail'] ?? ''}',
        onAir: j['onAir'] == true,
        onAirSince: since is String ? DateTime.tryParse(since) : null,
        bookings: j['bookings'] is String ? j['bookings'] as String : null,
        roomType: '${j['roomType'] ?? ''}',
      );
    } catch (_) {
      return null;
    }
  }
}

/// Totals for the "This week" notice. Counts only, nothing about who.
class WeekTotals {
  const WeekTotals({required this.shoots, required this.bytes, required this.failed});
  final int shoots;
  final int bytes;
  final int failed;
}

class ReadResult {
  const ReadResult({required this.reachable, this.rooms = const []});
  final bool reachable;
  final List<RoomStatusData> rooms;
}

/// Reads the staff stats folder. Read only: Board never writes there.
class StatsReader {
  StatsReader(this.folder);
  final String folder;

  /// Same limit as Hopper: stats files are tiny, so anything big is junk.
  static const maxFile = 64 * 1024;

  Future<String> _readSmall(File f) async {
    if (await f.length() > maxFile) throw const FormatException('too big');
    return f.readAsString();
  }

  /// Reads every room file. `reachable` is false when the folder can't be
  /// reached, so the screen can keep its last picture.
  Future<ReadResult> readRooms() async {
    if (folder.trim().isEmpty) return const ReadResult(reachable: false);
    try {
      final root = Directory(folder);
      if (!await root.exists()) return const ReadResult(reachable: false);
      final dir = Directory(p.join(folder, 'rooms'));
      if (!await dir.exists()) return const ReadResult(reachable: true);
      final out = <String, RoomStatusData>{};
      var seen = 0;
      await for (final e in dir.list().timeout(const Duration(seconds: 8))) {
        if (e is! File || !e.path.endsWith('.json')) continue;
        if (++seen > 500) break;
        try {
          final j = jsonDecode(await _readSmall(e));
          if (j is! Map<String, dynamic>) continue;
          final s = RoomStatusData.fromJson(j);
          if (s == null) continue;
          // Two files for one room (renamed computer)? Keep the newest.
          final old = out[s.room];
          if (old == null || s.updated.isAfter(old.updated)) out[s.room] = s;
        } catch (_) {}
      }
      final list = out.values.toList()..sort((a, b) => a.room.toLowerCase().compareTo(b.room.toLowerCase()));
      return ReadResult(reachable: true, rooms: list);
    } catch (_) {
      return const ReadResult(reachable: false);
    }
  }

  /// Offloads finished since Monday 00:00 this week.
  Future<WeekTotals?> readWeek(DateTime now) async {
    if (folder.trim().isEmpty) return null;
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    try {
      final dir = Directory(p.join(folder, 'offloads'));
      if (!await dir.exists()) return const WeekTotals(shoots: 0, bytes: 0, failed: 0);
      var shoots = 0, bytes = 0, failed = 0, seen = 0;
      await for (final e in dir.list().timeout(const Duration(seconds: 20))) {
        if (e is! File || !e.path.endsWith('.json')) continue;
        if (++seen > 20000) break;
        try {
          // Skip old files without opening them.
          if ((await e.lastModified()).isBefore(monday)) continue;
          final j = jsonDecode(await _readSmall(e));
          if (j is! Map<String, dynamic>) continue;
          final t = DateTime.tryParse('${j['time']}');
          if (t == null || t.isBefore(monday) || t.isAfter(now.add(const Duration(days: 1)))) continue;
          shoots++;
          bytes += (j['bytes'] as num?)?.toInt() ?? 0;
          failed += (j['failed'] as num?)?.toInt() ?? 0;
        } catch (_) {}
      }
      return WeekTotals(shoots: shoots, bytes: bytes, failed: failed);
    } catch (_) {
      return null;
    }
  }
}

const _timeWords = {
  'h',
  'hr',
  'hrs',
  'hour',
  'hours',
  'm',
  'min',
  'mins',
  'minute',
  'minutes',
  's',
  'sec',
  'secs',
  'second',
  'seconds',
  'less',
  'than',
  'a',
  'an',
  'about',
  'under',
  'left',
};

/// Pulls "9 min left" out of Hopper's detail line (e.g.
/// "Normal footage · 2 cards · 9 min left"). Only a part made of numbers and
/// time words is used, so nothing else from `detail` can ever reach the screen.
String? timeLeftFromDetail(String detail) {
  for (final raw in detail.split(RegExp(r'[·|\n]')).reversed) {
    final part = raw.trim().toLowerCase();
    if (!part.endsWith('left')) continue;
    final words = part.split(RegExp(r'\s+'));
    if (words.length > 6) continue;
    final ok = words.every((w) => RegExp(r'^\d+[hms]?$').hasMatch(w) || _timeWords.contains(w));
    if (!ok || !words.any((w) => RegExp(r'\d').hasMatch(w) || w == 'less')) continue;
    return words.where((w) => w != 'about').join(' ');
  }
  return null;
}
