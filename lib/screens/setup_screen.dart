import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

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
                Align(alignment: Alignment.centerRight, child: _fit(ChunkyButton(label: 'Cancel', onPressed: () => Navigator.of(ctx).pop()))),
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
    return Scaffold(
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        HopperTopBar(
          middle: Text('BOARD', style: mono(13, c.muted)),
          trailing: [
            IntrinsicWidth(child: ChunkyButton(label: 'Done', kind: ButtonStyleKind.primary, height: 44, onPressed: _done)),
          ],
        ),
        Expanded(
          child: FadeSlideIn(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(44, 30, 44, 26),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const MonoLabel('Staff · set up a screen'),
                const SizedBox(height: 6),
                Text('What should this screen show?', style: display(44, c.ink)),
                const SizedBox(height: 20),
                Expanded(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: _left(c)),
                    const SizedBox(width: 26),
                    SizedBox(width: 330, child: _right(c)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _left(HopperColors c) {
    final door = s.mode == BoardMode.door;
    return ListView(padding: const EdgeInsets.only(right: 8, bottom: 20), children: [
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
          note: _rooms.isEmpty ? 'Rooms appear here once the stats folder is set and rooms have written to it.' : 'Tap the room this screen sits by.',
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
      _switchCard(c, 'Live copying progress', 'From the stats folder Hopper already writes', s.showProgress, (v) => s.showProgress = v),
      _switchCard(c, 'Room bookings', 'From the bookings in each room’s Hopper settings', s.showBookings, (v) => s.showBookings = v),
      if (!door) ...[
        _switchCard(c, 'Notices and tips', 'Staff type them in. Up to 10.', s.showNotices, (v) => s.showNotices = v),
        if (s.showNotices) _noticesCard(c),
      ],
      _card(
        c,
        title: 'Dark at night',
        note: s.darkAtNight
            ? 'Screen goes dark ${_h(s.nightFrom)}–${_h(s.nightTo)}'
            : 'Off. The screen stays on all the time.',
        trailing: HopperSwitch(value: s.darkAtNight, onChanged: (v) => _change(() => s.darkAtNight = v)),
        below: !s.darkAtNight
            ? null
            : Row(children: [
                _hourPicker(c, 'From', s.nightFrom, (v) => s.nightFrom = v),
                const SizedBox(width: 24),
                _hourPicker(c, 'Until', s.nightTo, (v) => s.nightTo = v),
              ]),
      ),
      _switchCard(c, 'Reduce motion', 'Stops the glow, blinking and scrolling tips', s.reduceMotion, (v) => s.reduceMotion = v),
      _card(
        c,
        title: 'Stats folder',
        note: 'The staff-only folder the Hopper room computers write to. Board only reads it.',
        below: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: HopperTextField(controller: _folder, hint: r'e.g. /Volumes/Media/Hopper Stats or \\server\media\Hopper Stats', onChanged: (t) => s.statsFolder = t.trim())),
            const SizedBox(width: 10),
            IntrinsicWidth(child: ChunkyButton(label: 'Choose…', height: 44, onPressed: _chooseFolder)),
            const SizedBox(width: 10),
            IntrinsicWidth(
              child: ChunkyButton(label: 'Test', height: 44, kind: ButtonStyleKind.quiet, onPressed: () async {
                s.statsFolder = _folder.text.trim();
                await s.save();
                await _testFolder();
              }),
            ),
          ]),
          if (_folderNote != null) ...[
            const SizedBox(height: 8),
            Text(_folderNote!, style: body(13, _folderOk ? c.success : c.danger, weight: FontWeight.w600)),
          ],
        ]),
      ),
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
      _updatesCard(c),
    ]);
  }

  Widget _right(HopperColors c) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: c.successSoft, borderRadius: BorderRadius.circular(14)),
        child: Text.rich(TextSpan(style: body(14, c.successInk, height: 1.5), children: const [
          TextSpan(text: 'Read-only. ', style: TextStyle(fontWeight: FontWeight.w700)),
          TextSpan(text: 'Hopper Board only reads the stats folder. It can’t change anything, so it’s safe on a screen in a corridor.'),
        ])),
      ),
      const SizedBox(height: 12),
      InkBox(
        radius: 16,
        child: Text('Never shows shoot codes, names or footage. Courses come from each room’s bookings.', style: body(14, c.ink, height: 1.5)),
      ),
      const SizedBox(height: 12),
      InkBox(
        radius: 16,
        child: Text('To get back here: move the mouse or tap the screen, then the gear in the corner. Or press Ctrl+, (⌘, on a Mac).',
            style: body(14, c.ink, height: 1.5)),
      ),
      const Spacer(),
      InkBox(
        radius: 16,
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
      const SizedBox(height: 12),
      ChunkyButton(label: 'Close Hopper Board', icon: Icons.power_settings_new, expand: true, kind: ButtonStyleKind.quiet, onPressed: _close),
    ]);
  }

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
        borderColor: c.lineSoft,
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
