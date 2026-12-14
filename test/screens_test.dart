// Draws every Hopper Board screen in both designs (Classic and Pro) at
// 1280×720 and 1360×860, with the real fonts. Any overflow fails the test,
// the same check main Hopper runs on its own screens.
//
// To save pictures of every screen, run with SCREENSHOTS=1. They go in
// build/screens/.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hopper_board/board/room_view.dart';
import 'package:hopper_board/board/settings.dart';
import 'package:hopper_board/screens/board_bits.dart';
import 'package:hopper_board/screens/corridor_view.dart';
import 'package:hopper_board/screens/door_view.dart';
import 'package:hopper_board/screens/notices_view.dart';
import 'package:hopper_board/screens/pin_dialog.dart';
import 'package:hopper_board/screens/setup_screen.dart';
import 'package:hopper_board/theme.dart';
import 'package:hopper_board/widgets/motion.dart';

final now = DateTime(2026, 12, 11, 14, 32);
const sizes = [Size(1280, 720), Size(1360, 860)];
final saveShots = Platform.environment['SCREENSHOTS'] == '1';

Future<void> loadFonts() async {
  for (final family in ['Inter', 'SpaceGrotesk', 'JetBrainsMono']) {
    final bytes = File('assets/fonts/$family.ttf').readAsBytesSync();
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
  // Material icons, so pictures show real icons rather than boxes.
  final icons =
      File('${Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())))).load();
  }
}

RoomView v(String room, RoomKind kind, String line,
        {double? progress, DateTime? since, String? until, String? label, String? next, String? then, String? freeFrom, String? left}) =>
    RoomView(
      room: room,
      kind: kind,
      line: line,
      progress: progress,
      onAirSince: since,
      until: until,
      bookingLabel: label,
      nextText: next,
      thenText: then,
      freeFrom: freeFrom,
      timeLeft: left,
    );

final onAir = v('Podcast Room', RoomKind.onAir, 'Recording for 24 min',
    since: now.subtract(const Duration(minutes: 24, seconds: 13)), label: 'L3 Media Y1', freeFrom: '15:00');
final rooms = [
  v('Media Room 2', RoomKind.copying, 'L3 Media Y1 · about 9 min left',
      progress: 0.41, left: '9 min left', until: '16:00', label: 'L3 Media Y1'),
  v('Edit Suite', RoomKind.inUse, 'L2 Creative Media · until 16:00', until: '16:00', label: 'L2 Creative Media'),
  v('Studio', RoomKind.booked, 'BCT Showreel · 13:00–17:00', until: '17:00', label: 'BCT Showreel'),
  v('Apprentice Mac 1', RoomKind.free, 'All day'),
  v('Apprentice Mac 2 with a very long room name', RoomKind.offline, 'Not heard from for 12 min'),
  v('Media Room 1', RoomKind.free, 'Until 15:00, then L3 Media Y2', until: '15:00', next: '15:00–17:00 L3 Media Y2', then: 'free'),
  v('Sound Booth', RoomKind.free, 'Rest of the day'),
  v('Green Screen', RoomKind.booked, 'Creative Media L2 · 14:00–16:30', until: '16:30', label: 'Creative Media L2'),
  v('Kit Room', RoomKind.inUse, 'Someone’s using it'),
];
const tips = ['Please don’t knock while a room is on air', '·', 'Take a photo of your shoot code before you leave'];

/// The screen as BoardScreen draws it: theme for the design, then the
/// fixed-size canvas scaled to the window.
Widget boardScreen(Widget view, {required bool pro, required Brightness brightness}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(brightness, pro: pro),
      home: Scaffold(body: BoardCanvas(child: view)),
    );

Future<void> draw(WidgetTester tester, String name, Size size, Widget app) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(RepaintBoundary(key: const ValueKey('shot'), child: app));
  await tester.pump(const Duration(milliseconds: 500));
  expect(tester.takeException(), isNull, reason: '$name at ${size.width.toInt()}×${size.height.toInt()}');
  if (saveShots) await shot(tester, '${name}_${size.height.toInt()}');
}

Future<void> shot(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/screens/$name.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    await loadFonts();
    // Animations still run in Reduce motion = off; pumping a fixed time is enough.
    Motion.reduce = false;
  });

  for (final pro in [false, true]) {
    final design = pro ? 'pro' : 'classic';

    group('$design design', () {
      setUp(() => HopperType.pro = pro);
      tearDown(() => HopperType.pro = false);

      for (final size in sizes) {
        final at = '${size.width.toInt()}×${size.height.toInt()}';

        testWidgets('corridor, six rooms, $at', (tester) async {
          await draw(
            tester,
            '${design}_corridor',
            size,
            boardScreen(
              CorridorView(
                heading: 'MEDIA DEPARTMENT · GROUND FLOOR',
                now: now,
                bigOnAir: const [],
                tiles: rooms.take(6).toList(),
                tips: tips,
                emptyTitle: '',
                emptyText: '',
              ),
              pro: pro,
              brightness: Brightness.dark,
            ),
          );
        });

        testWidgets('corridor, nine rooms over two pages, $at', (tester) async {
          await draw(
            tester,
            '${design}_corridor_nine',
            size,
            boardScreen(
              CorridorView(
                heading: 'MEDIA DEPARTMENT · GROUND FLOOR',
                now: now,
                bigOnAir: const [],
                tiles: rooms,
                tips: tips,
                emptyTitle: '',
                emptyText: '',
                pages: 2,
              ),
              pro: pro,
              brightness: Brightness.dark,
            ),
          );
        });

        testWidgets('corridor, one room on air, $at', (tester) async {
          await draw(
            tester,
            '${design}_corridor_on_air',
            size,
            boardScreen(
              CorridorView(
                heading: 'MEDIA DEPARTMENT · GROUND FLOOR',
                now: now,
                bigOnAir: [onAir],
                tiles: rooms.take(6).toList(),
                tips: tips,
                emptyTitle: '',
                emptyText: '',
              ),
              pro: pro,
              brightness: Brightness.dark,
            ),
          );
        });

        testWidgets('corridor, two rooms on air, $at', (tester) async {
          await draw(
            tester,
            '${design}_corridor_two_on_air',
            size,
            boardScreen(
              CorridorView(
                heading: 'MEDIA DEPARTMENT · GROUND FLOOR',
                now: now,
                bigOnAir: [onAir, v('Studio', RoomKind.onAir, 'Recording just started')],
                tiles: rooms.take(3).toList(),
                tips: tips,
                emptyTitle: '',
                emptyText: '',
              ),
              pro: pro,
              brightness: Brightness.dark,
            ),
          );
        });

        testWidgets('corridor, no rooms yet, $at', (tester) async {
          await draw(
            tester,
            '${design}_corridor_empty',
            size,
            boardScreen(
              CorridorView(
                heading: 'Media department',
                now: now,
                bigOnAir: const [],
                tiles: const [],
                tips: tips,
                emptyTitle: 'No rooms yet',
                emptyText: 'Rooms show up here once each room’s Hopper has the same stats folder set.',
              ),
              pro: pro,
              brightness: Brightness.dark,
            ),
          );
        });

        final doors = <String, RoomView?>{
          'free': rooms[5],
          'free_all_day': rooms[3],
          'on_air': onAir,
          'copying': rooms[0],
          'in_use': rooms[1],
          'booked': rooms[2],
          'offline': rooms[4],
          'waiting': null,
        };
        for (final e in doors.entries) {
          testWidgets('door, ${e.key}, $at', (tester) async {
            await draw(
              tester,
              '${design}_door_${e.key}',
              size,
              boardScreen(
                DoorView(roomName: 'Podcast Room', room: e.value, now: now, showBookings: true),
                pro: pro,
                brightness: pro ? Brightness.dark : Brightness.light,
              ),
            );
          });
        }

        testWidgets('door, portrait screen, $at', (tester) async {
          await draw(
            tester,
            '${design}_door_portrait',
            Size(size.height, size.width),
            boardScreen(
              DoorView(roomName: 'Podcast Room', room: onAir, now: now, showBookings: true),
              pro: pro,
              brightness: pro ? Brightness.dark : Brightness.light,
            ),
          );
        });

        testWidgets('notices slide, $at', (tester) async {
          await draw(
            tester,
            '${design}_notices',
            size,
            boardScreen(
              NoticesView(
                heading: 'MEDIA DEPARTMENT · GROUND FLOOR',
                cards: [
                  staffNotice('Studio closed Monday: Lighting rig is being fixed. Book Media Room 1 instead.'),
                  const NoticeCard(NoticeKind.week, 'This week', '46 shoots copied', '2.1 TB safe on the server. Every file checked.'),
                  NoticeCard(NoticeKind.howTo, 'How to', howToTips[0].$1, howToTips[0].$2),
                ],
                slide: 0,
                slides: 9,
                onAirRooms: const ['Podcast Room', 'Studio'],
              ),
              pro: pro,
              brightness: Brightness.dark,
            ),
          );
        });

        testWidgets('notices slide, long notice, $at', (tester) async {
          await draw(
            tester,
            '${design}_notices_long',
            size,
            boardScreen(
              NoticesView(
                heading: 'Media department',
                cards: [
                  staffNotice('Please remember that all kit must come back to the cupboard by five o’clock on Friday, '
                      'including tripods, lights, every SD card and the spare batteries, so the next group can use them.'),
                  NoticeCard(NoticeKind.howTo, 'How to', howToTips[1].$1, howToTips[1].$2),
                ],
                slide: 3,
                slides: 9,
                onAirRooms: const [],
              ),
              pro: pro,
              brightness: Brightness.dark,
            ),
          );
        });

        Widget setupApp(BoardSettings s) => MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildTheme(Brightness.light, pro: pro),
              darkTheme: buildTheme(Brightness.dark, pro: pro),
              themeMode: pro ? ThemeMode.dark : ThemeMode.light,
              home: SetupScreen(settings: s, knownRooms: const ['Edit Suite', 'Media Room 1', 'Media Room 2', 'Podcast Room', 'Studio']),
            );

        BoardSettings setupSettings({bool door = false}) => BoardSettings.memory()
          ..design = design
          ..mode = door ? BoardMode.door : BoardMode.corridor
          ..doorRoom = 'Podcast Room'
          ..darkAtNight = true
          ..notices = ['Studio closed Monday: Book Media Room 1 instead.', 'Kit back by 17:00'];

        testWidgets('staff setup, every section, $at', (tester) async {
          final s = setupSettings();
          await draw(tester, '${design}_setup', size, setupApp(s));
          if (pro) {
            // Pro: one section at a time from the sidebar.
            for (final section in ['What it shows', 'Notices', 'Screen care', 'Server', 'Staff & security', 'Look & sound', 'Updates']) {
              await tester.tap(find.text(section).first);
              await tester.pump(const Duration(milliseconds: 400));
              expect(tester.takeException(), isNull, reason: '$section at $at');
              if (saveShots) {
                await shot(tester, '${design}_setup_${section.toLowerCase().replaceAll(RegExp('[^a-z]+'), '_')}_${size.height.toInt()}');
              }
            }
          } else {
            // Classic: one long page. Scroll to the bottom.
            await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
            await tester.pump(const Duration(milliseconds: 400));
            expect(tester.takeException(), isNull);
            if (saveShots) {
              await shot(tester, '${design}_setup_scrolled_${size.height.toInt()}');
            }
          }
        });

        testWidgets('staff setup, door screen, $at', (tester) async {
          await draw(tester, '${design}_setup_door', size, setupApp(setupSettings(door: true)));
        });

        testWidgets('design switch changes straight away, $at', (tester) async {
          final s = setupSettings();
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(ListenableBuilder(
            listenable: s,
            builder: (context, _) {
              HopperType.pro = s.pro;
              return MaterialApp(
                theme: buildTheme(Brightness.light, pro: s.pro),
                darkTheme: buildTheme(Brightness.dark, pro: s.pro),
                themeMode: s.pro ? ThemeMode.dark : ThemeMode.light,
                home: SetupScreen(settings: s, knownRooms: const ['Studio']),
              );
            },
          ));
          await tester.pump();
          if (pro) {
            await tester.tap(find.text('Look & sound').first);
            await tester.pump(const Duration(milliseconds: 400));
          }
          final choice = find.widgetWithText(DesignChoice, pro ? 'Classic' : 'Pro');
          // Classic's long list only builds what's on screen, so scroll down to it.
          if (!pro) await tester.scrollUntilVisible(choice, 300, scrollable: find.byType(Scrollable).first);
          await tester.ensureVisible(choice);
          await tester.pump(const Duration(milliseconds: 400));
          await tester.tap(choice);
          // One frame to rebuild with the new theme, then let the theme change finish.
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(s.pro, !pro);
          expect(tester.takeException(), isNull);
          final c = HopperColors.of(tester.element(find.byType(SetupScreen)));
          expect(c.pro, !pro);
        });

        testWidgets('staff PIN dialogs, $at', (tester) async {
          final s = setupSettings();
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(RepaintBoundary(
            key: const ValueKey('shot'),
            child: MaterialApp(
              theme: buildTheme(Brightness.dark, pro: pro),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: TextButton(onPressed: () => setStaffPin(context, s), child: const Text('open')),
                  ),
                ),
              ),
            ),
          ));
          await tester.tap(find.text('open'));
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull);
          expect(find.text('Set a staff PIN'), findsOneWidget);
          if (saveShots) {
            await shot(tester, '${design}_pin_${size.height.toInt()}');
          }
        });
      }
    });
  }

  for (final size in [const Size(1280, 720), const Size(1360, 860), const Size(1920, 1080), const Size(1080, 1920)]) {
    testWidgets('the board fills the whole screen at ${size.width.toInt()}×${size.height.toInt()}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: BoardCanvas(child: SizedBox.expand(key: ValueKey('board'))))));
      // v1.0.0 left screens bigger than the canvas unscaled in the top-left corner.
      final r = tester.getRect(find.byKey(const ValueKey('board')));
      expect(r.left, moreOrLessEquals(0, epsilon: 0.5));
      expect(r.top, moreOrLessEquals(0, epsilon: 0.5));
      expect(r.width, moreOrLessEquals(size.width, epsilon: 0.5));
      expect(r.height, moreOrLessEquals(size.height, epsilon: 0.5));
    });
  }

  test('sentence case for Pro labels', () {
    expect(sentenceCase('MEDIA DEPARTMENT · GROUND FLOOR'), 'Media department · Ground floor');
    expect(sentenceCase('Media department'), 'Media department');
    expect(sentenceCase('NOTICE'), 'Notice');
  });
}
