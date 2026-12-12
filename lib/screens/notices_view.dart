import 'package:flutter/material.dart';

import '../board/board_colors.dart';
import '../room.dart';
import '../theme.dart';
import 'board_bits.dart';

enum NoticeKind { staff, week, howTo }

class NoticeCard {
  const NoticeCard(this.kind, this.label, this.title, this.text);
  final NoticeKind kind;
  final String label;
  final String title;
  final String text;
}

/// How-to tips for the notices slides (from Hopper's room tips, plus Board's own).
const howToTips = <(String, String)>[
  ('Lost your code?', 'Tap “Find my footage”, then “Can’t remember”. Or ask staff.'),
  ...roomTips,
];

/// A staff notice. "Heading: the rest" shows the heading big.
NoticeCard staffNotice(String text) {
  final t = text.trim();
  final i = t.indexOf(':');
  if (i > 0 && i <= 40 && i < t.length - 1) {
    return NoticeCard(NoticeKind.staff, 'NOTICE', t.substring(0, i).trim(), t.substring(i + 1).trim());
  }
  return NoticeCard(NoticeKind.staff, 'NOTICE', t, '');
}

/// Notices, weekly totals and how-to tips. Shown between the room views;
/// the board moves to the next slide every 15 seconds.
class NoticesView extends StatelessWidget {
  const NoticesView({
    super.key,
    required this.heading,
    required this.cards,
    required this.slide,
    required this.slides,
    required this.onAirRooms,
  });
  final String heading;
  final List<NoticeCard> cards;
  final int slide;
  final int slides;
  final List<String> onAirRooms;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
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
              Text('Notices and tips', style: display(46, c.ink, height: 1.1)),
            ]),
          ),
          // Someone on air? Still say so while the notices are up.
          if (onAirRooms.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(color: BoardColors.onAir, borderRadius: BorderRadius.circular(999)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const BlinkDot(color: BoardColors.white, size: 14),
                const SizedBox(width: 10),
                Text('ON AIR · ${onAirRooms.join(', ')}', style: body(18, BoardColors.white, weight: FontWeight.w700)),
              ]),
            ),
        ]),
        const SizedBox(height: 22),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: 18),
              Expanded(child: _Card(card: cards[i])),
            ],
          ]),
        ),
        const SizedBox(height: 18),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < slides; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Container(
              width: i == slide ? 30 : 8,
              height: 8,
              decoration: BoxDecoration(color: i == slide ? c.accent : c.line, borderRadius: BorderRadius.circular(9)),
            ),
          ],
        ]),
      ]),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.card});
  final NoticeCard card;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final (Color bg, Color fg) = switch (card.kind) {
      NoticeKind.staff => (HopperColors.light.warnBg, HopperColors.light.ink),
      NoticeKind.week => (c.panel, c.ink),
      NoticeKind.howTo => (c.accent, c.onAccent),
    };
    final long = card.title.length > 60;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(22), border: Border.all(color: c.line, width: 2)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(card.label, style: mono(13, fg.withValues(alpha: 0.8), weight: FontWeight.w600, letterSpacing: 1)),
        const SizedBox(height: 12),
        Flexible(
          child: Text(card.title,
              overflow: TextOverflow.fade, style: display(long ? 28 : 38, fg, height: 1.08)),
        ),
        if (card.text.isNotEmpty) ...[
          const SizedBox(height: 12),
          Flexible(child: Text(card.text, overflow: TextOverflow.fade, style: body(20, fg.withValues(alpha: 0.9), height: 1.5))),
        ],
      ]),
    );
  }
}
