import 'dart:io';

import 'package:flutter/material.dart' show Colors, Size;
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';

/// Full screen, no title bar, and closing goes through the staff PIN
/// (the same idea as Hopper's "Keep Hopper open").
class Kiosk {
  Kiosk._();

  static Future<void> start() async {
    await windowManager.ensureInitialized();
    const options = WindowOptions(
      title: 'Hopper Board',
      titleBarStyle: TitleBarStyle.hidden,
      backgroundColor: Colors.black,
      size: Size(1280, 720),
    );
    await windowManager.waitUntilReadyToShow(options, () async {
      await windowManager.setPreventClose(true);
      await windowManager.show();
      await windowManager.focus();
      await windowManager.setFullScreen(true);
    });
  }

  /// Closes the app for real (after the PIN has been checked).
  static Future<void> quit() async {
    try {
      await windowManager.setPreventClose(false);
      await windowManager.setFullScreen(false);
    } catch (_) {}
    exit(0);
  }

  /// Turns "start at login" on or off for this user. No admin rights needed.
  static Future<void> setStartAtLogin(bool on) async {
    try {
      final exe = Platform.resolvedExecutable;
      if (Platform.isWindows) {
        const key = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';
        if (on) {
          await Process.run('reg', ['add', key, '/v', 'Hopper Board', '/t', 'REG_SZ', '/d', '"$exe"', '/f']);
        } else {
          await Process.run('reg', ['delete', key, '/v', 'Hopper Board', '/f']);
        }
      } else if (Platform.isMacOS) {
        final home = Platform.environment['HOME'] ?? '';
        if (home.isEmpty) return;
        final plist = File(p.join(home, 'Library', 'LaunchAgents', 'com.jaydanjaytech.hopperboard.plist'));
        if (!on) {
          if (await plist.exists()) await plist.delete();
          return;
        }
        // .../Hopper Board.app/Contents/MacOS/Hopper Board -> .../Hopper Board.app
        final app = p.dirname(p.dirname(p.dirname(exe)));
        await plist.parent.create(recursive: true);
        await plist.writeAsString('''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>com.jaydanjaytech.hopperboard</string>
  <key>ProgramArguments</key>
  <array><string>/usr/bin/open</string><string>-a</string><string>${_xml(app)}</string></array>
  <key>RunAtLoad</key><true/>
</dict>
</plist>
''');
      }
    } catch (_) {}
  }

  static String _xml(String s) =>
      s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
}
