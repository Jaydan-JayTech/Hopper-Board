import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/motion.dart';

/// Lays a screen out on a fixed-size canvas (short side 765, like the
/// mock-ups' 1360 × 765 at 16:9) and scales it to fill any TV or monitor,
/// so text is the same size on a 32" door screen and a 65" corridor TV.
class BoardCanvas extends StatelessWidget {
  const BoardCanvas({super.key, required this.child, this.shortSide = 765});
  final Widget child;
  final double shortSide;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      if (!w.isFinite || !h.isFinite || w <= 0 || h <= 0) return child;
      final scale = min(w, h) / shortSide;
      // The outer SizedBox makes the FittedBox fill the window. Without it a
      // FittedBox given loose constraints keeps its child's size, so screens
      // bigger than the canvas (a 1080p TV) were never scaled up.
      return SizedBox(
        width: w,
        height: h,
        child: FittedBox(
          fit: BoxFit.fill,
          child: SizedBox(width: w / scale, height: h / scale, child: child),
        ),
      );
    });
  }
}

/// A coloured dot that blinks on and off (the REC dot). Still with Reduce motion.
class BlinkDot extends StatefulWidget {
  const BlinkDot({super.key, required this.color, required this.size});
  final Color color;
  final double size;
  @override
  State<BlinkDot> createState() => _BlinkDotState();
}

class _BlinkDotState extends State<BlinkDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.off(context)) {
      _c.stop();
      _c.value = 0;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Opacity(
          opacity: _c.value < 0.5 ? 1 : 0.25,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
          ),
        ),
      );
}

/// The soft red glow round an ON AIR tile or door screen.
class OnAirGlow extends StatefulWidget {
  const OnAirGlow(
      {super.key, required this.child, required this.color, required this.background, required this.radius, required this.border});
  final Widget child;
  final Color color;
  final Color background;
  final double radius;
  final Border border;
  @override
  State<OnAirGlow> createState() => _OnAirGlowState();
}

class _OnAirGlowState extends State<OnAirGlow> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.off(context)) {
      _c.stop();
      _c.value = 0.5;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final t = Curves.easeInOut.transform(_c.value);
          return Container(
            decoration: BoxDecoration(
              color: widget.background,
              borderRadius: BorderRadius.circular(widget.radius),
              border: widget.border,
              boxShadow: [
                BoxShadow(color: widget.color.withValues(alpha: 0.25 * t), spreadRadius: 6 * t),
                BoxShadow(color: widget.color.withValues(alpha: 0.55 + 0.25 * t), blurRadius: 40 + 30 * t),
              ],
            ),
            child: child,
          );
        },
      );
}

/// Thin progress bar that glides to new values (corridor tiles, door screen).
class ThinBar extends StatelessWidget {
  const ThinBar({super.key, required this.fraction, required this.color, required this.track, this.height = 10});
  final double fraction;
  final Color color;
  final Color track;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(color: track, borderRadius: BorderRadius.circular(999)),
      clipBehavior: Clip.antiAlias,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: fraction.clamp(0.0, 1.0)),
        duration: Motion.d(context, 600),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(widthFactor: v, heightFactor: 1, child: ColoredBox(color: color)),
        ),
      ),
    );
  }
}

/// Small "Can’t reach the server" note. The screen keeps its last picture.
class ServerNote extends StatelessWidget {
  const ServerNote({super.key});

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration:
          BoxDecoration(color: c.warnBg, borderRadius: BorderRadius.circular(999), border: Border.all(color: c.line, width: c.pro ? 1 : 2)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.cloud_off_outlined, size: 18, color: c.warnInk),
        const SizedBox(width: 8),
        Text('Can’t reach the server', style: body(14, c.warnInk, weight: FontWeight.w600)),
      ]),
    );
  }
}

/// A small label: UPPERCASE MONO in Classic, sentence case Inter in Pro
/// (the STYLE-PRO.md rule for labels).
class BoardLabel extends StatelessWidget {
  const BoardLabel(this.text, {super.key, required this.color, this.size = 13});
  final String text;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Text(
      c.pro ? sentenceCase(text) : text.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: c.pro ? body(size, color, weight: FontWeight.w600) : mono(size, color, weight: FontWeight.w600, letterSpacing: 1),
    );
  }
}

/// "MEDIA DEPARTMENT · GROUND FLOOR" -> "Media department · Ground floor".
/// Text that isn't all capitals is left as the staff typed it.
String sentenceCase(String s) {
  if (s != s.toUpperCase() || s.toLowerCase() == s) return s;
  return s.split(' · ').map((part) {
    final t = part.trim().toLowerCase();
    return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
  }).join(' · ');
}
