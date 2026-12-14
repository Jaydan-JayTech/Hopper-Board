import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../board/board_colors.dart';
import '../board/kiosk.dart';
import '../board/settings.dart';
import '../board/stats_reader.dart';
import '../board/updater.dart';
import '../board/version.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/top_bar.dart';
import 'pin_dialog.dart';

/// Staff setup: corridor or door, which rooms, what's shown, dark at night,
/// the stats folder and the staff PIN. Opened with the staff PIN.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.settings, required this.knownRooms});
  final BoardSettings settings;
  final List<String> knownRooms;
  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  BoardSettings get s => widget.settings;
  late final _heading = TextEditingController(text: s.heading);
  late final _folder = TextEditingController(text: s.statsFolder);
  late final List<TextEditingController> _notices = [for (final n in s.notices) TextEditingController(text: n)];
  late List<String> _rooms = widget.knownRooms;
  String? _folderNote;
  bool _folderOk = false;
  String? _updateNote;
  bool _checking = false;
  String? _whatsNew; // this version's release notes, from GitHub
  int _page = 0; // Pro sidebar section

  @override
  void initState() {
    super.initState();
    if (s.statsFolder.isNotEmpty) _testFolder();
    Updater.release(appVersion).then((r) {
      if (mounted && r != null && r.notes.trim().isNotEmpty) setState(() => _whatsNew = r.notes.trim());
    });
  }

  @override
  void dispose() {
    _heading.dispose();
    _folder.dispose();
    for (final n in _notices) {
      n.dispose();
    }
    super.dispose();
  }

  void _change(VoidCallback f) {
    setState(f);
    Motion.reduce = s.reduceMotion;
    s.save();
  }

  Future<void> _testFolder() async {
    final path = _folder.text.trim();
    if (path.isEmpty) {
      setState(() {
        _folderOk = false;
        _folderNote = 'Choose the stats folder that the Hopper room computers write to.';
      });
      return;
    }
    final r = await StatsReader(path).readRooms();
    if (!mounted) return;
    setState(() {
      _folderOk = r.reachable;
      if (!r.reachable) {
        _folderNote = 'Can’t reach that folder from this computer.';
      } else if (r.rooms.isEmpty) {
        _folderNote = 'Found the folder, but no rooms have written to it yet.';
      } else {
        _folderNote = 'Found ${r.rooms.length} ${r.rooms.length == 1 ? 'room' : 'rooms'}.';
        _rooms = {..._rooms, ...r.rooms.map((x) => x.room)}.toList()..sort();
      }
    });
  }

  Future<void> _chooseFolder() async {
    final path = await getDirectoryPath(confirmButtonText: 'Use this folder');
    if (path == null) return;
    _folder.text = path;
    _change(() => s.statsFolder = path);
    await _testFolder();
  }

  void _saveNotices() {
    s.notices = [for (final n in _notices) n.text.trim()].where((t) => t.isNotEmpty).take(BoardSettings.maxNotices).toList();
    s.save();
  }

  Future<void> _checkUpdates() async {
    setState(() {
      _checking = true;
      _updateNote = 'Checking…';
    });
    final u = await Updater.check(beta: s.betaUpdates);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _updateNote = Updater.lastMessage;
    });
    if (u == null) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Install version ${u.version}?', style: display(26, HopperColors.of(ctx).ink)),
        content: Text('Hopper Board closes, updates and opens again by itself.', style: body(15, HopperColors.of(ctx).soft)),
        actions: [
          _fit(ChunkyButton(label: 'Not now', onPressed: () => Navigator.of(ctx).pop(false))),
          _fit(ChunkyButton(label: 'Install', kind: ButtonStyleKind.primary, onPressed: () => Navigator.of(ctx).pop(true))),
        ],
      ),
    );
    if (go != true || !mounted) return;
    await _install(u, undo: s.undoBadUpdate);
  }

  Future<void> _install(UpdateInfo u, {required bool undo}) async {
    setState(() {
      _checking = true;
      _updateNote = 'Downloading ${u.version}…';
    });
    final file = await Updater.download(u);
    if (file != null) {
      if (mounted) setState(() => _updateNote = 'Installing ${u.version}…');
      _saveNotices();
      await s.save();
      if (await Updater.install(file, undo: undo, startedMarker: s.startedMarker(u.version))) {
        await Kiosk.quit();
        return;
      }
    }
    if (mounted) {
      setState(() {
        _checking = false;
        _updateNote = Updater.lastMessage;
      });
    }
  }

  /// Go back to an older version (setup is already behind the staff PIN,
  /// and the PIN and settings stay as they are).
  Future<void> _goBack() async {
    setState(() => _updateNote = 'Looking for older versions…');
    final all = await Updater.releases();
    if (!mounted) return;
    setState(() => _updateNote = all == null ? 'Couldn’t reach GitHub' : null);
    if (all == null) return;
    final older = all.where((r) => r.hasDownload && Updater.compareVersions(r.tag, appVersion) < 0).toList();
    final pick = await showDialog<ReleaseInfo>(
      context: context,
      builder: (ctx) {
        final c = HopperColors.of(ctx);
        return Dialog(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: SizedBox(
              width: 460,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const MonoLabel('Staff only'),
                const SizedBox(height: 6),
                Text('Go back to an older version', style: display(28, c.ink)),
                const SizedBox(height: 6),
                Text('Your PIN and settings keep working. Automatic updates will move it forward again overnight unless you turn them off.',
                    style: body(14, c.soft, height: 1.45)),
                const SizedBox(height: 16),
                if (older.isEmpty)
                  Text('There are no older versions yet.', style: body(15, c.muted))
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 320),
                    child: ListView(shrinkWrap: true, children: [
                      for (final r in older)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: ChunkyButton(
                            label: '${r.version}${r.prerelease ? ' (beta)' : ''}  ·  ${r.name}',
                            kind: ButtonStyleKind.quiet,
                            expand: true,
                            onPressed: () => Navigator.of(ctx).pop(r),
                          ),
                        ),
                    ]),
                  ),
                const SizedBox(height: 12),
                Align(
                    alignment: Alignment.centerRight, child: _fit(ChunkyButton(label: 'Cancel', onPressed: () => Navigator.of(ctx).pop()))),
              ]),
            ),
          ),
        );
      },
    );
    if (pick == null || !mounted) return;
    final u = await Updater.prepare(pick);
    if (!mounted) return;
    if (u == null) {
      setState(() => _updateNote = Updater.lastMessage);
      return;
    }
    // No "undo" here: going back is the undo.
    await _install(u, undo: false);
  }

  Future<void> _done() async {
    _saveNotices();
    s.heading = _heading.text.trim().isEmpty ? 'MEDIA DEPARTMENT' : _heading.text.trim();
    s.statsFolder = _folder.text.trim();
    await s.save();
    if (!s.hasPin) {
      if (!mounted) return;
      final ok = await setStaffPin(context, s);
      if (!ok) return;
    }
    await Kiosk.setStartAtLogin(s.startAtLogin);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _close() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Close Hopper Board?', style: display(26, HopperColors.of(ctx).ink)),
        content: Text('The screen will show the desktop until Board is opened again.', style: body(15, HopperColors.of(ctx).soft)),
        actions: [
          _fit(ChunkyButton(label: 'Keep it open', onPressed: () => Navigator.of(ctx).pop(false))),
          _fit(ChunkyButton(label: 'Close Board', kind: ButtonStyleKind.dark, onPressed: () => Navigator.of(ctx).pop(true))),
        ],
      ),
    );
    if (sure == true) {
      _saveNotices();
      await s.save();
      await Kiosk.quit();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Scaffold(body: c.pro ? _proLayout(c) : _classicLayout(c));
  }

  // ---- Sections: the same settings in both designs ----

  List<_Section> _sections(HopperColors c) {
    final door = s.mode == BoardMode.door;
    return [
      _Section('This screen', 'Corridor or door, and which rooms.', [
        Row(children: [
          Expanded(
            child: ChunkyButton(
              label: 'Corridor: all rooms',
              height: 56,
              fontSize: 16,
              expand: true,
              kind: door ? ButtonStyleKind.secondary : ButtonStyleKind.primary,
              onPressed: () => _change(() => s.mode = BoardMode.corridor),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ChunkyButton(
              label: 'One room door',
              height: 56,
              fontSize: 16,
              expand: true,
              kind: door ? ButtonStyleKind.primary : ButtonStyleKind.secondary,
              onPressed: () => _change(() => s.mode = BoardMode.door),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        if (door)
          _card(
            c,
            title: 'Room for this door',
            note: _rooms.isEmpty
                ? 'Rooms appear here once the stats folder is set and rooms have written to it.'
                : 'Tap the room this screen sits by.',
            below: _rooms.isEmpty
                ? null
                : Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final r in _rooms)
                      ChunkyButton(
                        label: r,
                        height: 40,
                        kind: s.doorRoom == r ? ButtonStyleKind.dark : ButtonStyleKind.quiet,
                        onPressed: () => _change(() => s.doorRoom = r),
                      ),
                  ]),
          )
        else ...[
          _card(
            c,
            title: 'Rooms to show',
            note: _rooms.isEmpty
                ? 'Every room that writes to the stats folder. New rooms show up by themselves.'
                : _rooms.where((r) => !s.hiddenRooms.contains(r)).join(', '),
            below: _rooms.isEmpty
                ? null
                : Column(children: [
                    for (final r in _rooms)
                      ToggleRow(
                        label: r,
                        value: !s.hiddenRooms.contains(r),
                        onChanged: (v) => _change(() => v ? s.hiddenRooms.remove(r) : s.hiddenRooms.add(r)),
                      ),
                  ]),
          ),
          _card(c,
              title: 'Heading',
              note: 'The small orange line above “Rooms right now”',
              below: HopperTextField(controller: _heading, onChanged: (t) => s.heading = t, hint: 'MEDIA DEPARTMENT · GROUND FLOOR')),
        ],
      ]),
      _Section('What it shows', 'Turn parts of the screen on or off.', [
        _switchCard(c, 'Live copying progress', 'From the stats folder Hopper already writes', s.showProgress, (v) => s.showProgress = v),
        _switchCard(c, 'Room bookings', 'From the bookings in each room’s Hopper settings', s.showBookings, (v) => s.showBookings = v),
        if (!door)
          _switchCard(c, 'Notices and tips', 'Slides between the room views. Staff type them in.', s.showNotices, (v) => s.showNotices = v),
      ]),
      _Section('Notices', 'Up to 10, typed by staff. Corridor screens only.', [
        if (!door && s.showNotices)
          _noticesCard(c)
        else
          _card(c,
              title: 'Notices are off', note: door ? 'Door screens only show their room.' : 'Turn on “Notices and tips” in What it shows.'),
      ]),
      _Section('Screen care', 'Keeps the TV from wearing out.', [
        _card(
          c,
          title: 'Dark at night',
          note: s.darkAtNight ? 'Screen goes dark ${_h(s.nightFrom)}–${_h(s.nightTo)}' : 'Off. The screen stays on all the time.',
          trailing: HopperSwitch(value: s.darkAtNight, onChanged: (v) => _change(() => s.darkAtNight = v)),
          below: !s.darkAtNight
              ? null
              : Wrap(spacing: 24, runSpacing: 8, children: [
                  _hourPicker(c, 'From', s.nightFrom, (v) => s.nightFrom = v),
                  _hourPicker(c, 'Until', s.nightTo, (v) => s.nightTo = v),
                ]),
        ),
        _card(c, title: 'Burn-in care', note: 'Everything shifts a few pixels every 3 minutes. Always on.'),
      ]),
      _Section('Server', 'Where the room computers write their status.', [
        _card(
          c,
          title: 'Stats folder',
          note: 'The staff-only folder the Hopper room computers write to. Board only reads it.',
          below: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            HopperTextField(
                controller: _folder,
                hint: r'e.g. /Volumes/Media/Hopper Stats or \\server\media\Hopper Stats',
                onChanged: (t) => s.statsFolder = t.trim()),
            const SizedBox(height: 10),
            Row(children: [
              _fit(ChunkyButton(label: 'Choose…', height: 40, onPressed: _chooseFolder)),
              const SizedBox(width: 10),
              _fit(ChunkyButton(
                label: 'Test',
                height: 40,
                kind: ButtonStyleKind.quiet,
                onPressed: () async {
                  s.statsFolder = _folder.text.trim();
                  await s.save();
                  await _testFolder();
                },
              )),
            ]),
            if (_folderNote != null) ...[
              const SizedBox(height: 8),
              Text(_folderNote!, style: body(13, _folderOk ? c.success : c.danger, weight: FontWeight.w600)),
            ],
          ]),
        ),
        // Classic shows this in its right-hand column instead.
        if (c.pro) _readOnlyNote(c),
      ]),
      _Section('Staff & security', 'PIN, start at login and closing Board.', [
        _card(
          c,
          title: 'Staff PIN',
          note: s.hasPin ? 'Set · locks for 5 minutes after 5 wrong tries' : 'Not set yet. Needed to open setup and to close Board.',
          trailing: _fit(ChunkyButton(
            label: s.hasPin ? 'Change' : 'Set PIN',
            height: 40,
            kind: s.hasPin ? ButtonStyleKind.secondary : ButtonStyleKind.primary,
            onPressed: () async {
              await setStaffPin(context, s);
              if (mounted) setState(() {});
            },
          )),
        ),
        _switchCard(c, 'Start at login', 'Opens full screen when the computer starts', s.startAtLogin, (v) => s.startAtLogin = v),
        _card(c,
            title: 'Getting back to setup',
            note: 'Move the mouse or tap the screen, then the gear in the corner. Or press Ctrl+, (⌘, on a Mac).'),
        _card(c, title: 'Privacy', note: 'Never shows shoot codes, names or footage. Courses come from each room’s bookings.'),
      ]),
      _Section('Look & sound', 'How Hopper Board looks on this screen.', [
        _designCard(c),
        _switchCard(c, 'Reduce motion', 'Stops the glow, blinking and scrolling tips', s.reduceMotion, (v) => s.reduceMotion = v),
      ]),
      _Section('Updates', 'How Hopper Board keeps itself up to date.', [
        _updatesCard(c),
        _versionCard(c),
      ]),
    ];
  }

  // ---- Classic: the one-page layout from the Board mock-up ----

  Widget _classicLayout(HopperColors c) {
    final sections = _sections(c);
    // Classic: every setting in one long list, with the version card in the right column.
    final left = [
      for (final sec in sections)
        if (sec.title != 'Updates') ...sec.children,
      _updatesCard(c),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      HopperTopBar(
        middle: Text('BOARD', style: mono(13, c.muted)),
        trailing: [
          IntrinsicWidth(child: ChunkyButton(label: 'Done', kind: ButtonStyleKind.primary, height: 44, onPressed: _done)),
        ],
      ),
      Expanded(
        child: FadeSlideIn(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(44, 26, 44, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const MonoLabel('Staff · set up a screen'),
              const SizedBox(height: 6),
              Text('What should this screen show?', maxLines: 1, overflow: TextOverflow.ellipsis, style: display(40, c.ink)),
              const SizedBox(height: 16),
              Expanded(
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: ListView(padding: const EdgeInsets.only(right: 8, bottom: 20), children: left)),
                  const SizedBox(width: 26),
                  SizedBox(
                    width: 330,
                    child: ListView(padding: const EdgeInsets.only(bottom: 20), children: [
                      _readOnlyNote(c),
                      _versionCard(c),
                      ChunkyButton(
                          label: 'Close Hopper Board',
                          icon: Icons.power_settings_new,
                          expand: true,
                          kind: ButtonStyleKind.quiet,
                          onPressed: _close),
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    ]);
  }

  // ---- Pro: the settings sidebar, like main Hopper's Settings ----

  Widget _proLayout(HopperColors c) {
    final sections = _sections(c);
    final i = _page.clamp(0, sections.length - 1);
    final sec = sections[i];
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        width: 250,
        padding: const EdgeInsets.fromLTRB(14, 20, 14, 16),
        decoration: BoxDecoration(color: c.lineSoft.withValues(alpha: 0.35), border: Border(right: BorderSide(color: c.line))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
            child: Row(children: [
              const LogoMark(size: 26),
              const SizedBox(width: 10),
              Expanded(child: Text('Hopper Board', overflow: TextOverflow.ellipsis, style: body(17, c.ink, weight: FontWeight.w700))),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            child: Text('Staff setup', style: body(12, c.muted, weight: FontWeight.w600)),
          ),
          Expanded(
            child: ListView(children: [
              for (var k = 0; k < sections.length; k++)
                _ProMenuItem(label: sections[k].title, selected: k == i, onTap: () => setState(() => _page = k)),
            ]),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.panel, borderRadius: BorderRadius.circular(10), border: Border.all(color: c.line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.mode == BoardMode.door ? 'Door screen' : 'Corridor screen', style: body(13, c.ink, weight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('Hopper Board $appVersion', style: body(12, c.soft)),
            ]),
          ),
          const SizedBox(height: 8),
          ChunkyButton(label: 'Close Hopper Board', height: 40, expand: true, kind: ButtonStyleKind.quiet, onPressed: _close),
        ]),
      ),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.fromLTRB(34, 24, 34, 16),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(sec.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(30, c.ink)),
                  const SizedBox(height: 4),
                  Text(sec.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: body(14, c.soft)),
                ]),
              ),
              const SizedBox(width: 14),
              _fit(ChunkyButton(label: 'Done', kind: ButtonStyleKind.primary, height: 42, onPressed: _done)),
            ]),
          ),
          Expanded(
            child: ListView(
              key: ValueKey(i),
              padding: const EdgeInsets.fromLTRB(34, 20, 34, 24),
              children: sec.children,
            ),
          ),
        ]),
      ),
    ]);
  }

  Widget _readOnlyNote(HopperColors c) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: c.successSoft,
            borderRadius: BorderRadius.circular(14),
            border: c.pro ? Border.all(color: c.success.withValues(alpha: 0.35)) : null,
          ),
          child: Text.rich(TextSpan(style: body(14, c.successInk, height: 1.5), children: const [
            TextSpan(text: 'Read-only. ', style: TextStyle(fontWeight: FontWeight.w700)),
            TextSpan(text: 'Hopper Board only reads the stats folder. It can’t change anything, so it’s safe on a screen in a corridor.'),
          ])),
        ),
      );

  Widget _versionCard(HopperColors c) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkBox(
          radius: c.pro ? 14 : 16,
          borderColor: c.pro ? c.line : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Hopper Board $appVersion', style: body(15, c.ink, weight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(_updateNote ?? 'github.com/$updateRepo', style: body(13, c.muted)),
            if (_whatsNew != null) ...[
              const SizedBox(height: 10),
              const MonoLabel('What’s new'),
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 140),
                child: SingleChildScrollView(child: Text(_whatsNew!, style: body(13, c.soft, height: 1.45))),
              ),
            ],
            const SizedBox(height: 10),
            ChunkyButton(label: 'Check for updates', height: 40, expand: true, onPressed: _checking ? null : _checkUpdates),
          ]),
        ),
      );

  /// The Classic / Pro picker, the same as main Hopper's Settings › Look & sound › Design.
  Widget _designCard(HopperColors c) => _card(
        c,
        title: 'Design',
        note: 'Changes straight away. Matches the Design setting in main Hopper.',
        below: LayoutBuilder(builder: (context, box) {
          final classic = DesignChoice(
            title: 'Classic',
            sub: 'Ink outlines and Space Grotesk. Dark corridor, light door screens.',
            preview: const DesignPreview(pro: false),
            selected: !s.pro,
            onTap: () => _change(() => s.design = 'classic'),
          );
          final pro = DesignChoice(
            title: 'Pro',
            sub: 'Dark, calm and clean, like an editing app. Every screen dark.',
            preview: const DesignPreview(pro: true),
            selected: s.pro,
            onTap: () => _change(() => s.design = 'pro'),
          );
          // Side by side when there's room, one above the other when not.
          if (box.maxWidth < 520) return Column(children: [classic, const SizedBox(height: 12), pro]);
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: classic),
            const SizedBox(width: 16),
            Expanded(child: pro),
          ]);
        }),
      );

  Widget _noticesCard(HopperColors c) {
    return _card(
      c,
      title: 'Notices',
      note: 'One per box. Start with a heading and a colon to make it big, e.g. “Studio closed: back on Monday”.',
      below: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < _notices.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Expanded(child: HopperTextField(controller: _notices[i], hint: 'Notice ${i + 1}', onChanged: (_) => _saveNotices())),
              const SizedBox(width: 8),
              SquareIconButton(
                icon: Icons.close,
                tooltip: 'Remove',
                onPressed: () => setState(() {
                  _notices.removeAt(i).dispose();
                  _saveNotices();
                }),
              ),
            ]),
          ),
        if (_notices.length < BoardSettings.maxNotices)
          Align(
            alignment: Alignment.centerLeft,
            child: ChunkyButton(
              label: 'Add a notice',
              icon: Icons.add,
              height: 40,
              kind: ButtonStyleKind.quiet,
              onPressed: () => setState(() => _notices.add(TextEditingController())),
            ),
          ),
      ]),
    );
  }

  /// Hopper's Updates settings, in one card.
  Widget _updatesCard(HopperColors c) {
    return _card(
      c,
      title: 'Updates',
      note: 'How Hopper Board keeps itself up to date from GitHub.',
      below: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: 'Automatic updates', style: body(14, c.ink, weight: FontWeight.w600)),
              TextSpan(text: '  Installs overnight between 2 and 5 am', style: body(13, c.muted)),
            ])),
          ),
          const SizedBox(width: 12),
          Segmented<bool>(
            options: const [(true, 'Overnight'), (false, 'Off')],
            value: s.autoUpdate,
            onChanged: (v) => _change(() => s.autoUpdate = v),
          ),
        ]),
        const SizedBox(height: 4),
        ToggleRow(
          label: 'Undo a bad update',
          hint: 'Puts the old version back if a new one won’t open',
          value: s.undoBadUpdate,
          onChanged: (v) => _change(() => s.undoBadUpdate = v),
        ),
        ToggleRow(
          label: 'Beta versions',
          hint: 'Try new features early',
          value: s.betaUpdates,
          onChanged: (v) => _change(() => s.betaUpdates = v),
        ),
        ToggleRow(
          label: 'Show “what’s new”',
          hint: 'A small note on the screen after an update',
          value: s.showWhatsNew,
          onChanged: (v) => _change(() => s.showWhatsNew = v),
        ),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: 'Go back to an older version', style: body(14, c.ink, weight: FontWeight.w600)),
              TextSpan(text: '  Your PIN keeps working', style: body(13, c.muted)),
            ])),
          ),
          const SizedBox(width: 12),
          _fit(ChunkyButton(label: 'Choose…', height: 40, onPressed: _checking ? null : _goBack)),
        ]),
      ]),
    );
  }

  /// ChunkyButton needs a width limit when it sits in a Row.
  Widget _fit(Widget b) => IntrinsicWidth(child: b);

  String _h(int h) => '${h.toString().padLeft(2, '0')}:00';

  Widget _hourPicker(HopperColors c, String label, int value, ValueChanged<int> set) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text(label, style: body(14, c.muted, weight: FontWeight.w600)),
      const SizedBox(width: 10),
      SquareIconButton(icon: Icons.remove, tooltip: 'Earlier', onPressed: () => _change(() => set((value + 23) % 24))),
      SizedBox(width: 76, child: Text(_h(value), textAlign: TextAlign.center, style: display(22, c.ink))),
      SquareIconButton(icon: Icons.add, tooltip: 'Later', onPressed: () => _change(() => set((value + 1) % 24))),
    ]);
  }

  Widget _switchCard(HopperColors c, String title, String note, bool value, ValueChanged<bool> set) =>
      _card(c, title: title, note: note, trailing: HopperSwitch(value: value, onChanged: (v) => _change(() => set(v))));

  /// A settings row like the mock-up: white card, soft border, title + note.
  Widget _card(HopperColors c, {required String title, required String note, Widget? trailing, Widget? below}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkBox(
        radius: 16,
        borderColor: c.pro ? c.line : c.lineSoft,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: body(15, c.ink, weight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(note, style: body(13, c.muted)),
              ]),
            ),
            if (trailing != null) ...[const SizedBox(width: 14), trailing],
          ]),
          if (below != null) ...[const SizedBox(height: 12), below],
        ]),
      ),
    );
  }
}

class _Section {
  const _Section(this.title, this.sub, this.children);
  final String title;
  final String sub;
  final List<Widget> children;
}

class _ProMenuItem extends StatelessWidget {
  const _ProMenuItem({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? c.lineSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.centerLeft,
              child: Text(label,
                  overflow: TextOverflow.ellipsis,
                  style: body(14, selected ? c.ink : c.soft, weight: selected ? FontWeight.w700 : FontWeight.w500)),
            ),
          ),
        ),
      ),
    );
  }
}

/// One Design choice with its little preview (from main Hopper's settings).
class DesignChoice extends StatelessWidget {
  const DesignChoice(
      {super.key, required this.title, required this.sub, required this.preview, required this.selected, required this.onTap});
  final String title;
  final String sub;
  final Widget preview;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: '$title design',
      child: Material(
        color: c.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: selected ? BorderSide(color: c.accent, width: 3) : BorderSide(color: c.line, width: c.pro ? 1 : 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ExcludeSemantics(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                preview,
                const SizedBox(height: 10),
                Row(children: [
                  Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                      size: 20, color: selected ? c.accent : c.muted),
                  const SizedBox(width: 8),
                  Expanded(child: Text(title, style: body(16, c.ink, weight: FontWeight.w700))),
                  if (selected) Text('In use', style: body(12, c.accent, weight: FontWeight.w700)),
                ]),
                const SizedBox(height: 4),
                Text(sub, style: body(13, c.soft, height: 1.4)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A tiny drawing of each design's corridor screen.
class DesignPreview extends StatelessWidget {
  const DesignPreview({super.key, required this.pro});
  final bool pro;

  @override
  Widget build(BuildContext context) {
    final c = pro ? HopperColors.proDark : HopperColors.light;
    final outline = pro ? Border.all(color: c.edge) : Border.all(color: c.ink, width: 1.5);
    Widget block({double? w, double h = 8, Color? color}) =>
        Container(width: w, height: h, decoration: BoxDecoration(color: color ?? c.ink, borderRadius: BorderRadius.circular(3)));
    Widget tile(Color fill, {int flex = 10}) => Expanded(
          flex: flex,
          child: Container(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(8),
              border: pro ? (fill == c.panel ? outline : null) : outline,
              boxShadow: pro ? null : [BoxShadow(color: c.ink, offset: const Offset(3, 3))],
            ),
          ),
        );
    return Container(
      height: 120,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(10), border: outline),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [block(w: 40, h: 6), const Spacer(), block(w: 26, h: 10)]),
        const SizedBox(height: 10),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            tile(BoardColors.onAir, flex: 14),
            const SizedBox(width: 8),
            tile(c.panel),
            const SizedBox(width: 8),
            tile(c.panel),
          ]),
        ),
      ]),
    );
  }
}
