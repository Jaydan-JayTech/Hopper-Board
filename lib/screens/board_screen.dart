import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

import '../board/board_colors.dart';
import '../board/kiosk.dart';
import '../board/room_view.dart';
import '../board/settings.dart';
import '../board/stats_reader.dart';
import '../board/updater.dart';
import '../board/version.dart';
import '../room.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import 'board_bits.dart';
import 'corridor_view.dart';
import 'door_view.dart';
import 'notices_view.dart';
import 'pin_dialog.dart';
import 'setup_screen.dart';

/// The wall display. Reads the stats folder every 2 seconds and shows the
/// corridor (with notices slides between the room views) or one door.
class BoardScreen extends StatefulWidget {
  const BoardScreen({super.key, required this.settings});
  final BoardSettings settings;
  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> with WindowListener {
  BoardSettings get s => widget.settings;

  final _focus = FocusNode();
  Timer? _poll, _tick, _weekTimer, _updateTimer;
  DateTime _now = DateTime.now();

  List<RoomStatusData> _rooms = [];
  bool _everRead = false;
  bool _reading = false;
  bool _reachable = true;
  WeekTotals? _week;
  DateTime? _lastUpdateCheck;

  // Slides: which slot we're on and when it started.
  int _slot = 0;
  DateTime _slotStarted = DateTime.now();

  // Gear button shows for a few seconds after the mouse moves or the screen is tapped.
  DateTime _gearUntil = DateTime.fromMillisecondsSinceEpoch(0);
  bool _dialogOpen = false;

  // "What's new": a small note for a few minutes after an update.
  String? _updatedFrom;
  DateTime _updatedUntil = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _startedTimer;

  static const roomsSeconds = 30;
  static const roomsPageSeconds = 20;
  static const noticeSeconds = 15;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    Motion.reduce = s.reduceMotion;
    _read();
    _readWeek();
    _poll = Timer.periodic(const Duration(seconds: 2), (_) => _read());
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    _weekTimer = Timer.periodic(const Duration(minutes: 5), (_) => _readWeek());
    _updateTimer = Timer.periodic(const Duration(minutes: 20), (_) => _maybeUpdate());
    _afterUpdate();
    // Show the gear for a few seconds at start so staff know where setup is.
    _gearUntil = DateTime.now().add(const Duration(seconds: 10));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!s.isSetUp) _openSetup(skipPin: true);
    });
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    _poll?.cancel();
    _tick?.cancel();
    _weekTimer?.cancel();
    _updateTimer?.cancel();
    _startedTimer?.cancel();
    _focus.dispose();
    super.dispose();
  }

  // ---- Data ----

  Future<void> _read() async {
    if (_reading) return;
    _reading = true;
    try {
      final r = await StatsReader(s.statsFolder).readRooms();
      if (!mounted) return;
      setState(() {
        _reachable = r.reachable;
        // Can't reach the server? Keep the last picture.
        if (r.reachable) {
          _rooms = r.rooms;
          _everRead = true;
        }
      });
    } finally {
      _reading = false;
    }
  }

  Future<void> _readWeek() async {
    final w = await StatsReader(s.statsFolder).readWeek(DateTime.now());
    if (mounted && w != null) setState(() => _week = w);
  }

  /// After an update: show "what's new", and after a minute of running write
  /// the marker that tells "Undo a bad update" this version started properly.
  void _afterUpdate() {
    final last = s.lastRunVersion;
    if (last.isNotEmpty && Updater.compareVersions(last, appVersion) != 0 && s.showWhatsNew) {
      _updatedFrom = last;
      _updatedUntil = DateTime.now().add(const Duration(minutes: 3));
    }
    if (last != appVersion) {
      s.lastRunVersion = appVersion;
      s.save();
    }
    _startedTimer = Timer(const Duration(seconds: 60), () async {
      try {
        await File(s.startedMarker(appVersion)).writeAsString(DateTime.now().toIso8601String());
      } catch (_) {}
    });
  }

  /// Installs updates overnight (2–5 am), at most every 6 hours.
  Future<void> _maybeUpdate() async {
    if (!s.autoUpdate || _dialogOpen) return;
    final now = DateTime.now();
    if (now.hour < 2 || now.hour >= 5) return;
    if (_lastUpdateCheck != null && now.difference(_lastUpdateCheck!) < const Duration(hours: 6)) return;
    _lastUpdateCheck = now;
    final u = await Updater.check(beta: s.betaUpdates);
    if (u == null) return;
    final f = await Updater.download(u);
    if (f == null) return;
    if (await Updater.install(f, undo: s.undoBadUpdate, startedMarker: s.startedMarker(u.version))) await Kiosk.quit();
  }

  void _onTick() {
    if (!mounted) return;
    final now = DateTime.now();
    final slots = _slotCount();
    final secs = now.difference(_slotStarted).inSeconds;
    if (secs >= _slotSeconds(_slot % slots, slots)) {
      _slot++;
      _slotStarted = now;
    }
    setState(() => _now = now);
  }

  // ---- What to show ----

  List<RoomView> _views() {
    final hidden = s.hiddenRooms;
    return [
      for (final r in _rooms)
        if (!hidden.contains(r.room)) buildRoomView(r, _now, showProgress: s.showProgress, showBookings: s.showBookings),
    ];
  }

  /// Corridor pages: (big ON AIR tiles, other tiles).
  List<(List<RoomView>, List<RoomView>)> _pages(List<RoomView> views) {
    final ordered = corridorOrder(views);
    final onAir = ordered.where((r) => r.kind == RoomKind.onAir).toList();
    final big = onAir.take(2).toList();
    final rest = ordered.skip(big.length).toList();
    final per = big.isEmpty ? 9 : 6;
    final pages = <(List<RoomView>, List<RoomView>)>[];
    for (var i = 0; i < rest.length; i += per) {
      pages.add((big, rest.sublist(i, i + per > rest.length ? rest.length : i + per)));
    }
    if (pages.isEmpty) pages.add((big, <RoomView>[]));
    return pages;
  }

  bool get _noticesOn => s.mode == BoardMode.corridor && s.showNotices;

  int _roomPageCount() => _pages(_views()).length;

  int _slotCount() => _roomPageCount() + (_noticesOn ? 1 : 0);

  int _slotSeconds(int pos, int slots) {
    final roomPages = slots - (_noticesOn ? 1 : 0);
    if (pos >= roomPages) return noticeSeconds;
    return roomPages == 1 ? roomsSeconds : roomsPageSeconds;
  }

  /// Notice cards for slide [n]: a staff notice, this week, and a how-to tip.
  (List<NoticeCard>, int, int) _noticeSlide(int n) {
    final staff = s.notices.map(staffNotice).toList();
    final slides = [staff.length, howToTips.length].reduce((a, b) => a > b ? a : b);
    final i = n % slides;
    final cards = <NoticeCard>[
      if (staff.isNotEmpty) staff[i % staff.length],
      if (_week != null)
        NoticeCard(
          NoticeKind.week,
          'This week',
          '${_week!.shoots} ${_week!.shoots == 1 ? 'shoot' : 'shoots'} copied',
          _week!.shoots == 0
              ? 'Shoots copied in the media rooms show up here.'
              : '${sizeText(_week!.bytes)} safe on the server.${_week!.failed == 0 ? ' Every file checked.' : ''}',
        ),
    ];
    final tip = howToTips[i % howToTips.length];
    cards.add(NoticeCard(NoticeKind.howTo, 'How to', tip.$1, tip.$2));
    // Only one card so far? Add a second tip so the slide isn't empty.
    if (cards.length < 3 && staff.isEmpty && _week == null) {
      final t2 = howToTips[(i + 1) % howToTips.length];
      cards.add(NoticeCard(NoticeKind.howTo, 'How to', t2.$1, t2.$2));
    }
    return (cards, i, slides);
  }

  List<String> _tips(List<RoomView> views) => [
        if (views.any((r) => r.kind == RoomKind.onAir)) 'Please don’t knock while a room is on air',
        'Take a photo of your shoot code before you leave',
        for (final t in roomTips) t.$1,
      ].expand((t) => [t, '·']).toList()
        ..removeLast();

  // ---- Staff ----

  Future<void> _openSetup({bool skipPin = false}) async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    try {
      if (!skipPin && !await askStaffPin(context, s, why: 'Staff setup')) return;
      if (!mounted) return;
      final known = {..._rooms.map((r) => r.room), if (s.doorRoom.isNotEmpty) s.doorRoom}.toList()..sort();
      await Navigator.of(context).push(MaterialPageRoute<void>(
        // No Theme wrapper: setup follows the app's theme, so the Design switch shows straight away.
        builder: (_) => SetupScreen(settings: s, knownRooms: known),
      ));
      if (!mounted) return;
      Motion.reduce = s.reduceMotion;
      _slot = 0;
      _slotStarted = DateTime.now();
      _read();
      _readWeek();
      setState(() {});
    } finally {
      _dialogOpen = false;
      _focus.requestFocus();
    }
  }

  @override
  void onWindowClose() async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    try {
      if (await askStaffPin(context, s, why: 'Close Hopper Board')) await Kiosk.quit();
    } finally {
      _dialogOpen = false;
    }
  }

  void _wake() {
    final until = DateTime.now().add(const Duration(seconds: 6));
    if (DateTime.now().isAfter(_gearUntil)) setState(() => _gearUntil = until);
    _gearUntil = until;
  }

  // ---- Build ----

  /// Moves everything a few pixels every 3 minutes so nothing burns into a TV.
  Offset _shift() {
    const steps = [Offset.zero, Offset(4, 2), Offset(-3, 4), Offset(2, -4), Offset(-4, -2), Offset(3, 3)];
    return steps[(_now.millisecondsSinceEpoch ~/ 180000) % steps.length];
  }

  @override
  Widget build(BuildContext context) {
    final views = _views();
    final night = s.inNightHours(_now);
    final door = s.mode == BoardMode.door;

    Widget screen;
    String key;
    if (night) {
      key = 'night';
      screen = _Night(now: _now);
    } else if (door) {
      key = 'door';
      final status = _rooms.where((r) => r.room == s.doorRoom).firstOrNull;
      screen = Theme(
        data: buildTheme(Brightness.light, pro: s.pro),
        child: DoorView(
          roomName: s.doorRoom,
          room: status == null ? null : buildRoomView(status, _now, showProgress: s.showProgress, showBookings: s.showBookings),
          now: _now,
          showBookings: s.showBookings,
        ),
      );
    } else {
      final pages = _pages(views);
      final slots = pages.length + (_noticesOn ? 1 : 0);
      final pos = _slot % slots;
      if (pos < pages.length) {
        key = 'rooms-$pos-${pages.length}';
        final (big, tiles) = pages[pos];
        screen = CorridorView(
          heading: s.heading,
          now: _now,
          bigOnAir: big,
          tiles: tiles,
          tips: _tips(views),
          page: pos,
          pages: pages.length,
          emptyTitle: !_everRead ? 'Looking for the rooms…' : 'No rooms yet',
          emptyText: !_everRead
              ? 'Hopper Board is looking for the stats folder on the server.'
              : 'Rooms show up here once each room’s Hopper has the same stats folder set.',
        );
      } else {
        final (cards, i, count) = _noticeSlide(_slot ~/ slots);
        key = 'notices-$i';
        screen = NoticesView(
          heading: s.heading,
          cards: cards,
          slide: i,
          slides: count,
          onAirRooms: [
            for (final r in views)
              if (r.kind == RoomKind.onAir) r.room
          ],
        );
      }
      screen = Theme(data: buildTheme(Brightness.dark, pro: s.pro), child: screen);
    }

    final bg = s.pro ? HopperColors.proDark.bg : (door && !night ? HopperColors.light.bg : HopperColors.dark.bg);
    final showGear = _now.isBefore(_gearUntil);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.comma, control: true): _openSetup,
        const SingleActivator(LogicalKeyboardKey.comma, meta: true): _openSetup,
      },
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        child: MouseRegion(
          onHover: (_) => _wake(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _wake,
            child: Scaffold(
              backgroundColor: night ? BoardColors.night : bg,
              body: Stack(children: [
                Positioned.fill(
                  child: TweenAnimationBuilder<Offset>(
                    tween: Tween(end: night ? Offset.zero : _shift()),
                    duration: Motion.d(context, 2000),
                    builder: (context, o, child) => Transform.translate(offset: o, child: child),
                    child: AnimatedSwitcher(
                      duration: Motion.d(context, 600),
                      child: KeyedSubtree(key: ValueKey(key), child: BoardCanvas(child: screen)),
                    ),
                  ),
                ),
                if (!_reachable && _everRead && !night)
                  Positioned(
                    right: 24,
                    bottom: 24,
                    child: Theme(
                      data: buildTheme(door ? Brightness.light : Brightness.dark, pro: s.pro),
                      child: const ServerNote(),
                    ),
                  ),
                if (_updatedFrom != null && _now.isBefore(_updatedUntil) && !night)
                  Positioned(
                    left: 24,
                    bottom: 24,
                    child: Theme(
                      data: buildTheme(door ? Brightness.light : Brightness.dark, pro: s.pro),
                      child: _UpdatedNote(from: _updatedFrom!),
                    ),
                  ),
                Positioned(
                  right: 20,
                  top: 20,
                  child: IgnorePointer(
                    ignoring: !showGear,
                    child: AnimatedOpacity(
                      opacity: showGear ? 1 : 0,
                      duration: Motion.d(context, 250),
                      child: Theme(
                        data: buildTheme(Brightness.light, pro: s.pro),
                        child: SquareIconButton(icon: Icons.settings_outlined, tooltip: 'Staff setup', onPressed: _openSetup),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Updated to 1.0.1" for a few minutes after an update.
class _UpdatedNote extends StatelessWidget {
  const _UpdatedNote({required this.from});
  final String from;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
          color: c.successSoft, borderRadius: BorderRadius.circular(999), border: Border.all(color: c.line, width: c.pro ? 1 : 2)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.check_circle_outline, size: 18, color: c.successInk),
        const SizedBox(width: 8),
        Text('Updated to Hopper Board $appVersion (was $from)', style: body(14, c.successInk, weight: FontWeight.w600)),
      ]),
    );
  }
}

/// Dark at night: a black screen with a tiny dim clock that wanders, so
/// staff can see Board is still running.
class _Night extends StatelessWidget {
  const _Night({required this.now});
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.dark;
    final step = (now.millisecondsSinceEpoch ~/ 60000) % 12;
    final align = Alignment(-0.8 + (step % 4) * 0.53, -0.7 + (step ~/ 4) * 0.7);
    return ColoredBox(
      color: BoardColors.night,
      child: Align(
        alignment: align,
        child: Text(clockText(now), style: display(28, c.line)),
      ),
    );
  }
}
