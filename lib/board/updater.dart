import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'version.dart';

/// One release on GitHub, with this computer's download.
class ReleaseInfo {
  ReleaseInfo({
    required this.tag,
    required this.name,
    required this.notes,
    required this.prerelease,
    required this.published,
    this.installer,
    this.installerName = '',
    this.sums,
  });

  final String tag;
  final String name;
  final String notes;
  final bool prerelease;
  final DateTime? published;
  final Uri? installer;
  final String installerName;
  final Uri? sums;

  String get version => tag.replaceFirst(RegExp(r'^[vV]'), '');
  bool get hasDownload => installer != null && sums != null;

  static ReleaseInfo? fromJson(Map<String, dynamic> j) {
    if (j['draft'] == true) return null;
    final tag = '${j['tag_name'] ?? ''}';
    if (tag.isEmpty) return null;
    final ext = Platform.isWindows ? '.exe' : '.dmg';
    Uri? installer, sums;
    var installerName = '';
    for (final a in (j['assets'] as List? ?? []).whereType<Map<String, dynamic>>()) {
      final name = '${a['name']}';
      final url = Uri.tryParse('${a['browser_download_url']}');
      if (name == 'SHA256SUMS.txt') sums = url;
      if (name.startsWith('Hopper-Board-') && name.toLowerCase().endsWith(ext)) {
        installer = url;
        installerName = name;
      }
    }
    return ReleaseInfo(
      tag: tag,
      name: '${j['name'] ?? tag}',
      notes: '${j['body'] ?? ''}',
      prerelease: j['prerelease'] == true,
      published: DateTime.tryParse('${j['published_at'] ?? ''}'),
      installer: installer,
      installerName: installerName,
      sums: sums,
    );
  }
}

/// A download that's ready to fetch, with the sha256 it must match.
class UpdateInfo {
  UpdateInfo({required this.release, required this.sha256});
  final ReleaseInfo release;
  final String sha256;
  String get version => release.version;
}

/// Updates from GitHub Releases, the same idea as Hopper:
/// - every download must match SHA256SUMS.txt from the same release
/// - "Undo a bad update" puts the old version back if the new one doesn't start
/// - beta versions (pre-releases) only if turned on
/// - staff can go back to an older version
class Updater {
  Updater._();

  static String? lastMessage;

  static const _api = 'https://api.github.com/repos/$updateRepo';

  static Future<String?> _get(Uri url, {bool api = false}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(url);
      req.headers.set('User-Agent', 'Hopper-Board/$appVersion');
      if (api) req.headers.set('Accept', 'application/vnd.github+json');
      final res = await req.close().timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) {
        await res.drain<void>();
        return null;
      }
      return await res.transform(utf8.decoder).join();
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// 1 if a > b, -1 if a < b, 0 if the same. "v1.2.0" and "1.2" both work.
  static int compareVersions(String a, String b) {
    List<int> parts(String v) =>
        v.replaceFirst(RegExp(r'^[vV]'), '').split(RegExp(r'[.+-]')).take(3).map((x) => int.tryParse(x) ?? 0).toList();
    final x = parts(a), y = parts(b);
    for (var i = 0; i < 3; i++) {
      final xi = i < x.length ? x[i] : 0, yi = i < y.length ? y[i] : 0;
      if (xi != yi) return xi > yi ? 1 : -1;
    }
    return 0;
  }

  /// Every release (newest first), or null if GitHub can't be reached.
  static Future<List<ReleaseInfo>?> releases() async {
    final text = await _get(Uri.parse('$_api/releases?per_page=50'), api: true);
    if (text == null) return null;
    try {
      final list = [
        for (final j in (jsonDecode(text) as List).whereType<Map<String, dynamic>>()) ReleaseInfo.fromJson(j),
      ].whereType<ReleaseInfo>().toList()
        ..sort((a, b) => compareVersions(b.tag, a.tag));
      return list;
    } catch (_) {
      return null;
    }
  }

  /// The release for one version (e.g. this one, for its notes or to undo).
  static Future<ReleaseInfo?> release(String version) async {
    final text = await _get(Uri.parse('$_api/releases/tags/v$version'), api: true);
    if (text == null) return null;
    try {
      return ReleaseInfo.fromJson(jsonDecode(text) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Gets the sha256 for a release's download. Null if it has none.
  static Future<UpdateInfo?> prepare(ReleaseInfo r) async {
    if (!r.hasDownload) {
      lastMessage = 'Version ${r.version} has no download for this computer';
      return null;
    }
    final sums = await _get(r.sums!);
    for (final line in LineSplitter.split(sums ?? '')) {
      final m = RegExp(r'^([0-9a-fA-F]{64})\s+\*?(.+)$').firstMatch(line.trim());
      if (m != null && m.group(2)!.trim() == r.installerName) {
        return UpdateInfo(release: r, sha256: m.group(1)!.toLowerCase());
      }
    }
    lastMessage = 'Version ${r.version} has no checksum, so it wasn’t installed';
    return null;
  }

  /// Looks for a newer version. Null if none (or GitHub can't be reached).
  static Future<UpdateInfo?> check({bool beta = false}) async {
    final all = await releases();
    if (all == null) {
      lastMessage = 'Couldn’t reach GitHub';
      return null;
    }
    final newer = all
        .where((r) => (beta || !r.prerelease) && r.hasDownload && compareVersions(r.tag, appVersion) > 0)
        .firstOrNull;
    if (newer == null) {
      lastMessage = 'Up to date';
      return null;
    }
    final u = await prepare(newer);
    if (u != null) lastMessage = 'Version ${newer.version}${newer.prerelease ? ' (beta)' : ''} is ready';
    return u;
  }

  /// Downloads and checks an installer. Null if it failed or didn't match.
  static Future<File?> download(UpdateInfo u) async {
    final dir = await Directory.systemTemp.createTemp('hopper_board_update');
    final file = File(p.join(dir.path, u.release.installerName));
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.getUrl(u.release.installer!);
      req.headers.set('User-Agent', 'Hopper-Board/$appVersion');
      final res = await req.close();
      if (res.statusCode != 200) {
        lastMessage = 'The download didn’t start';
        return null;
      }
      await res.pipe(file.openWrite());
      final digest = await sha256.bind(file.openRead()).first;
      if (digest.toString() != u.sha256) {
        lastMessage = 'The download didn’t match its checksum, so it wasn’t installed';
        await file.delete();
        return null;
      }
      return file;
    } catch (_) {
      lastMessage = 'The download didn’t finish';
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Installs a checked download, then Board quits and comes back on the new
  /// version. With [undo], if the new version hasn't written [startedMarker]
  /// within 2 minutes, the old version is put back.
  /// Returns true if Board should now quit.
  static Future<bool> install(File installer, {required bool undo, required String startedMarker}) async {
    try {
      final marker = File(startedMarker);
      if (await marker.exists()) await marker.delete();

      if (Platform.isWindows) {
        // To undo on Windows we need this version's installer too.
        File? old;
        if (undo) {
          final r = await release(appVersion);
          final u = r == null ? null : await prepare(r);
          if (u != null) old = await download(u);
        }
        final args = "'/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART','/CLOSEAPPLICATIONS'";
        final script = StringBuffer()
          ..writeln(r"$ErrorActionPreference = 'SilentlyContinue'")
          ..writeln('Start-Sleep -Seconds 2')
          // The installer starts Board again when it's done.
          ..writeln("Start-Process -FilePath '${_ps(installer.path)}' -ArgumentList $args -Wait");
        if (old != null) {
          script
            ..writeln('for (\$i = 0; \$i -lt 24; \$i++) {')
            ..writeln("  if (Test-Path '${_ps(startedMarker)}') { exit 0 }")
            ..writeln('  Start-Sleep -Seconds 5')
            ..writeln('}')
            ..writeln('# The new version did not start properly: put the old one back.')
            ..writeln("Start-Process -FilePath '${_ps(old.path)}' -ArgumentList $args -Wait");
        }
        final ps1 = File(p.join(installer.parent.path, 'hopper_board_update.ps1'));
        await ps1.writeAsString(script.toString());
        await Process.start(
          'powershell.exe',
          ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', ps1.path],
          mode: ProcessStartMode.detached,
        );
        return true;
      }

      if (Platform.isMacOS) {
        // .../Hopper Board.app/Contents/MacOS/Hopper Board -> .../Hopper Board.app
        final app = p.dirname(p.dirname(p.dirname(Platform.resolvedExecutable)));
        if (!app.endsWith('.app')) return false;
        final mount = await Directory.systemTemp.createTemp('hopper_board_dmg');
        final attach = await Process.run('hdiutil', ['attach', '-nobrowse', '-readonly', '-mountpoint', mount.path, installer.path]);
        if (attach.exitCode != 0) return false;
        final staged = '$app.new';
        try {
          final found = mount.listSync().whereType<Directory>().where((d) => d.path.endsWith('.app')).firstOrNull;
          if (found == null) return false;
          await Process.run('rm', ['-rf', staged]);
          final copy = await Process.run('ditto', [found.path, staged]);
          if (copy.exitCode != 0) return false;
        } finally {
          await Process.run('hdiutil', ['detach', mount.path, '-force']);
        }
        // Once Board has quit: keep the old app as .old, swap in the new one, open it.
        final a = _sh(app), n = _sh(staged), o = _sh('$app.old'), m = _sh(startedMarker);
        final script = StringBuffer()
          ..writeln('sleep 2')
          ..writeln('rm -rf "$o"')
          ..writeln('mv "$a" "$o" && mv "$n" "$a" || exit 1')
          ..writeln('open "$a"');
        if (undo) {
          script
            ..writeln('i=0; while [ \$i -lt 24 ]; do')
            ..writeln('  if [ -f "$m" ]; then rm -rf "$o"; exit 0; fi')
            ..writeln('  sleep 5; i=\$((i+1))')
            ..writeln('done')
            ..writeln('# The new version did not start properly: put the old one back.')
            ..writeln('pkill -f "$a/Contents/MacOS/"; sleep 2')
            ..writeln('rm -rf "$a" && mv "$o" "$a" && open "$a"');
        } else {
          script.writeln('rm -rf "$o"');
        }
        await Process.start('/bin/sh', ['-c', script.toString()], mode: ProcessStartMode.detached);
        return true;
      }
    } catch (_) {}
    lastMessage = 'Couldn’t start the installer';
    return false;
  }

  static String _ps(String s) => s.replaceAll("'", "''");

  static String _sh(String s) => s.replaceAll(r'\', r'\\').replaceAll('"', r'\"').replaceAll(r'$', r'\$').replaceAll('`', r'\`');
}
