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
    return NoticeCard(NoticeKind.staff, 'Notice', t.substring(0, i).trim(), t.substring(i + 1).trim());
  }
  return NoticeCard(NoticeKind.staff, 'Notice', t, '');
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
              BoardLabel(heading, color: c.accent, size: 14),
              const SizedBox(height: 4),
              Text('Notices and tips', maxLines: 1, overflow: TextOverflow.ellipsis, style: display(c.pro ? 44 : 46, c.ink, height: 1.1)),
            ]),
          ),
          // Someone on air? Still say so while the notices are up.
          if (onAirRooms.isNotEmpty) ...[
            const SizedBox(width: 16),
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(color: BoardColors.onAir, borderRadius: BorderRadius.circular(999)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const BlinkDot(color: BoardColors.white, size: 14),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text('ON AIR · ${onAirRooms.join(', ')}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: body(18, BoardColors.white, weight: FontWeight.w700)),
                    ),
                  ]),
                ),
              ),
            ),
          ],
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
              width: i == slide ? (c.pro ? 26 : 30) : (c.pro ? 6 : 8),
              height: c.pro ? 6 : 8,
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
    // Classic: yellow, panel and orange cards from the mock-up.
    // Pro: dark warning panel for notices, plain panels for the rest; orange only on the How to label.
    final (Color bg, Color fg, Color sub, Color label) = c.pro
        ? switch (card.kind) {
            NoticeKind.staff => (c.warnBg, c.warnInk, c.warnInk, c.warnInk),
            NoticeKind.week => (c.panel, c.ink, c.soft, c.muted),
            NoticeKind.howTo => (c.panel, c.ink, c.soft, c.accent),
          }
        : switch (card.kind) {
            NoticeKind.staff => (HopperColors.light.warnBg, HopperColors.light.ink, HopperColors.light.ink, HopperColors.light.ink),
            NoticeKind.week => (c.panel, c.ink, c.ink, c.ink),
            NoticeKind.howTo => (c.accent, c.onAccent, c.onAccent, c.onAccent),
          };
    final long = card.title.length > 60;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(c.pro ? 16 : 22),
        border: Border.all(color: c.line, width: c.pro ? 1 : 2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        BoardLabel(card.label, color: label.withValues(alpha: c.pro ? 1 : 0.8)),
        const SizedBox(height: 12),
        Flexible(
          child: Text(card.title, overflow: TextOverflow.fade, style: display(long ? 28 : 38, fg, height: 1.08)),
        ),
        if (card.text.isNotEmpty) ...[
          const SizedBox(height: 12),
          Flexible(
              child: Text(card.text, overflow: TextOverflow.fade, style: body(c.pro ? 19 : 20, sub.withValues(alpha: 0.9), height: 1.5))),
        ],
      ]),
    );
  }
}
