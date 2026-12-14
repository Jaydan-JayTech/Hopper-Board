import 'package:flutter/material.dart';

import '../board/board_colors.dart';
import '../board/room_view.dart';
import '../theme.dart';
import 'board_bits.dart';

/// One room, full screen, for a small screen by its door. A huge word you can
/// read from down the corridor: ON AIR, IN USE, BOOKED or FREE.
class DoorView extends StatelessWidget {
  const DoorView({super.key, required this.roomName, required this.room, required this.now, required this.showBookings});
  final String roomName;
  final RoomView? room;
  final DateTime now;
  final bool showBookings;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final r = room;

    late Color bg, fg;
    late String word, sub;
    String? info;
    var glow = false;

    String knockLine(String start) {
      final parts = <String>[
        if (r?.until != null) 'Until ${r!.until}',
        if ((r?.bookingLabel ?? '').isNotEmpty) r!.bookingLabel!,
      ];
      return parts.isEmpty ? start : '$start ${parts.join(' · ')}';
    }

    if (r == null) {
      bg = c.pro ? c.lineSoft : c.line;
      fg = c.ink;
      word = roomName.isEmpty ? 'SET UP' : 'WAITING';
      sub = roomName.isEmpty ? 'Pick this door’s room in staff setup' : 'Looking for this room’s computer…';
    } else {
      switch (r.kind) {
        case RoomKind.onAir:
          bg = BoardColors.onAir;
          fg = BoardColors.white;
          glow = true;
          word = 'ON AIR';
          sub = r.onAirSince == null ? 'Recording now' : 'Recording · ${recordingClock(r.onAirSince!, now)}';
          info = r.freeFrom == null ? 'Please don’t knock.' : 'Please don’t knock.\nFree from about ${r.freeFrom}.';
        case RoomKind.copying:
          bg = c.accent;
          fg = c.onAccent;
          word = 'IN USE';
          sub = r.timeLeft == null ? 'Copying footage' : 'Copying footage · ${r.timeLeft}';
          info = knockLine('Please knock.');
        case RoomKind.inUse:
          bg = c.accent;
          fg = c.onAccent;
          word = 'IN USE';
          sub = r.until == null ? 'Someone’s in the room' : 'until ${r.until}';
          info = knockLine('Please knock.');
        case RoomKind.booked:
          bg = BoardColors.yellow;
          fg = c.ink;
          word = 'BOOKED';
          sub = (r.bookingLabel ?? '').isEmpty ? 'Setting up · until ${r.until}' : '${r.bookingLabel} · until ${r.until}';
          info = 'Setting up? Knock first.';
        case RoomKind.free:
          bg = c.success;
          // Pro's green is lighter, so it takes dark text (like main Hopper's Pro buttons).
          fg = c.pro ? c.inkOnInk : BoardColors.white;
          word = 'FREE';
          sub = !showBookings ? 'Come in' : (r.until == null ? 'all day' : 'until ${r.until}');
          if (showBookings) {
            info = r.nextText == null ? 'No more bookings today.' : 'Next: ${r.nextText}\nThen: ${r.thenText ?? 'free'}';
          }
        case RoomKind.offline:
          bg = c.pro ? c.lineSoft : c.line;
          fg = c.ink;
          word = 'OFFLINE';
          sub = 'This screen can’t see the room’s computer';
          info = r.nextText == null ? null : 'Next booking: ${r.nextText}';
      }
    }

    final name = r?.room ?? roomName;
    final card = Padding(
      padding: const EdgeInsets.all(40),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(c.pro ? '${clockText(now)} · ${longDate(now)}' : '${clockText(now)} · ${longDate(now).toUpperCase()}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: c.pro
                    ? body(16, fg.withValues(alpha: 0.85), weight: FontWeight.w600)
                    : mono(16, fg.withValues(alpha: 0.85), weight: FontWeight.w600, letterSpacing: 1)),
          ),
        ]),
        const SizedBox(height: 10),
        Text(name.isEmpty ? 'Door screen' : name,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: display(c.pro ? 52 : 60, fg, height: 1.05)),
        const Spacer(),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(children: [
            if (r?.kind == RoomKind.onAir) ...[
              BlinkDot(color: fg, size: 50),
              const SizedBox(width: 24),
            ],
            Text(word, style: display(190, fg, weight: c.pro ? FontWeight.w800 : FontWeight.w700, height: 0.95)),
          ]),
        ),
        const SizedBox(height: 14),
        Text(sub, maxLines: 2, style: body(32, fg)),
        if (r?.kind == RoomKind.copying && r?.progress != null) ...[
          const SizedBox(height: 20),
          ThinBar(fraction: r!.progress!, color: c.onAccent, track: BoardColors.shade, height: 20),
        ],
        const Spacer(),
        if (info != null)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(color: BoardColors.shade, borderRadius: BorderRadius.circular(18)),
            child: Text(info, style: body(24, fg, height: 1.5)),
          ),
      ]),
    );

    // Classic: thick ink outline and hard shadow. Pro: just the colour panel.
    final border = c.pro ? const Border() : c.border(3);
    final radius = c.pro ? 18.0 : 30.0;
    return Container(
      color: c.bg,
      padding: const EdgeInsets.all(30),
      child: glow
          ? OnAirGlow(color: bg, background: bg, radius: radius, border: border, child: card)
          : Container(
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(radius),
                border: border,
                boxShadow: [BoxShadow(color: c.pro ? Colors.transparent : c.shadow, offset: const Offset(8, 8))],
              ),
              child: card,
            ),
    );
  }
}
