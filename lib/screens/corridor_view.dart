import 'package:flutter/material.dart';

import '../board/board_colors.dart';
import '../board/room_view.dart';
import '../theme.dart';
import '../widgets/motion.dart';
import 'board_bits.dart';

/// Tile colour for each state (dark corridor theme).
Color kindColor(RoomKind k, HopperColors c) => switch (k) {
      RoomKind.onAir => BoardColors.onAir,
      RoomKind.copying => c.accent,
      RoomKind.inUse || RoomKind.booked => BoardColors.yellow,
      RoomKind.free => c.success,
      RoomKind.offline => c.muted,
    };

String kindWord(RoomKind k) => switch (k) {
      RoomKind.onAir => 'ON AIR',
      RoomKind.copying => 'Copying',
      RoomKind.inUse => 'In use',
      RoomKind.booked => 'Booked',
      RoomKind.free => 'Free',
      RoomKind.offline => 'Offline',
    };

/// One page of the corridor screen: every room as a tile, a big clock, and the
/// scrolling tips bar. ON AIR rooms ([bigOnAir]) get a big glowing tile at the front.
class CorridorView extends StatelessWidget {
  const CorridorView({
    super.key,
    required this.heading,
    required this.now,
    required this.bigOnAir,
    required this.tiles,
    required this.tips,
    required this.emptyTitle,
    required this.emptyText,
    this.page = 0,
    this.pages = 1,
  });

  final String heading;
  final DateTime now;
  final List<RoomView> bigOnAir;
  final List<RoomView> tiles;
  final List<String> tips;
  final String emptyTitle;
  final String emptyText;
  final int page;
  final int pages;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final Widget grid;
    if (bigOnAir.isEmpty && tiles.isEmpty) {
      grid = _Empty(title: emptyTitle, text: emptyText);
    } else if (bigOnAir.isNotEmpty) {
      grid = Expanded(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            flex: 14,
            child: Column(children: [
              for (var i = 0; i < bigOnAir.length; i++) ...[
                if (i > 0) const SizedBox(height: 18),
                Expanded(child: _OnAirTile(room: bigOnAir[i], big: bigOnAir.length == 1)),
              ],
            ]),
          ),
          if (tiles.isNotEmpty) ...[
            const SizedBox(width: 18),
            Expanded(flex: 20, child: _Grid(tiles: tiles, columns: 2, stretch: true)),
          ],
        ]),
      );
    } else if (tiles.length > 6) {
      // 7–9 rooms: three rows that share the height.
      grid = Expanded(child: _Grid(tiles: tiles, columns: 3, stretch: true));
    } else {
      grid = _Grid(tiles: tiles, columns: 3, stretch: false);
    }

    return Container(
      color: c.bg,
      padding: const EdgeInsets.fromLTRB(40, 28, 40, 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(heading.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: mono(14, c.accent, weight: FontWeight.w600, letterSpacing: 1)),
              const SizedBox(height: 4),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('Rooms right now', style: display(54, c.ink, height: 1.1)),
                if (pages > 1) ...[
                  const SizedBox(width: 16),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text('${page + 1} of $pages', style: mono(14, c.muted, weight: FontWeight.w600)),
                  ),
                ],
              ]),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(clockText(now), style: display(64, c.ink, height: 1)),
            const SizedBox(height: 4),
            Text(longDate(now), style: body(16, c.muted)),
          ]),
        ]),
        const SizedBox(height: 24),
        if (bigOnAir.isEmpty && tiles.isNotEmpty && tiles.length <= 6) ...[grid, const Spacer()] else grid,
        const SizedBox(height: 18),
        TipsBar(tips: tips),
      ]),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.title, required this.text});
  final String title;
  final String text;
  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Expanded(
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          PulseDot(color: c.accent, size: 14),
          const SizedBox(height: 14),
          Text(title, style: display(40, c.ink)),
          const SizedBox(height: 8),
          SizedBox(width: 640, child: Text(text, textAlign: TextAlign.center, style: body(18, c.muted, height: 1.5))),
        ]),
      ),
    );
  }
}

/// Rows of tiles. [stretch] makes rows share the height (ON AIR layout).
class _Grid extends StatelessWidget {
  const _Grid({required this.tiles, required this.columns, required this.stretch});
  final List<RoomView> tiles;
  final int columns;
  final bool stretch;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += columns) {
      final row = Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var k = 0; k < columns; k++) ...[
          if (k > 0) const SizedBox(width: 18),
          Expanded(child: i + k < tiles.length ? _Tile(room: tiles[i + k], compact: stretch) : const SizedBox()),
        ],
      ]);
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 18));
      rows.add(stretch ? Expanded(child: row) : IntrinsicHeight(child: row));
    }
    if (stretch) {
      // Keep at least 3 row slots so two rooms don't become giant tiles.
      final count = (tiles.length / columns).ceil();
      for (var r = count; r < 3; r++) {
        rows.add(const SizedBox(height: 18));
        rows.add(const Expanded(child: SizedBox()));
      }
    }
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: stretch ? MainAxisSize.max : MainAxisSize.min,
        children: rows);
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.room, required this.compact});
  final RoomView room;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final col = kindColor(room.kind, c);
    final offline = room.kind == RoomKind.offline;
    final highlight = room.kind == RoomKind.copying || room.kind == RoomKind.onAir;
    final dot = room.kind == RoomKind.copying || room.kind == RoomKind.onAir
        ? PulseDot(color: col, size: 14)
        : Container(width: 14, height: 14, decoration: BoxDecoration(color: col, shape: BoxShape.circle));
    final content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(
          child: Text(room.room,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: display(compact ? 26 : 30, offline ? c.muted : c.ink)),
        ),
        const SizedBox(width: 10),
        dot,
      ]),
      const SizedBox(height: 6),
      Text(kindWord(room.kind), maxLines: 1, style: display(compact ? 36 : 40, col, height: 1)),
      const SizedBox(height: 6),
      Text(room.line, maxLines: 1, overflow: TextOverflow.ellipsis, style: body(compact ? 15 : 16, c.muted)),
      if (room.kind == RoomKind.copying && room.progress != null) ...[
        const SizedBox(height: 14),
        ThinBar(fraction: room.progress!, color: c.accent, track: c.line),
      ],
    ]);
    return Opacity(
      opacity: offline ? 0.7 : 1,
      child: Container(
        padding: compact ? const EdgeInsets.symmetric(horizontal: 22, vertical: 20) : const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
        decoration: BoxDecoration(
          color: c.panel,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: highlight ? col : c.line, width: 2),
        ),
        // Tall rooms lists shrink the words rather than cut them off.
        child: compact
            ? FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.topLeft, child: SizedBox(width: 340, child: content))
            : content,
      ),
    );
  }
}

class _OnAirTile extends StatelessWidget {
  const _OnAirTile({required this.room, required this.big});
  final RoomView room;
  final bool big;

  @override
  Widget build(BuildContext context) {
    const white = BoardColors.white;
    final pills = <String>[
      if ((room.bookingLabel ?? '').isNotEmpty) room.bookingLabel!,
      if (room.freeFrom != null) 'Free from about ${room.freeFrom}',
    ];
    return OnAirGlow(
      color: BoardColors.onAir,
      background: BoardColors.onAir,
      radius: 24,
      border: Border.all(color: white, width: 3),
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(room.room, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(32, white)),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(children: [
              BlinkDot(color: white, size: big ? 26 : 20),
              const SizedBox(width: 14),
              Text('ON AIR', style: display(big ? 82 : 60, white, height: 0.9)),
            ]),
          ),
          const SizedBox(height: 10),
          Text('${room.line} · please be quiet', maxLines: 2, style: body(big ? 20 : 17, white)),
          const Spacer(),
          if (pills.isNotEmpty)
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final t in pills)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(color: BoardColors.shade, borderRadius: BorderRadius.circular(999)),
                  child: Text(t, style: body(14, white, weight: FontWeight.w600)),
                ),
            ]),
        ]),
      ),
    );
  }
}

/// The orange bar along the bottom with tips scrolling past.
class TipsBar extends StatelessWidget {
  const TipsBar({super.key, required this.tips});
  final List<String> tips;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Container(
      height: 54,
      padding: const EdgeInsets.only(left: 20),
      decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(14)),
      clipBehavior: Clip.antiAlias,
      child: Row(children: [
        Icon(Icons.lightbulb_outline, size: 22, color: c.onAccent),
        const SizedBox(width: 6),
        Expanded(child: Marquee(items: tips, style: body(18, c.onAccent, weight: FontWeight.w600))),
      ]),
    );
  }
}
