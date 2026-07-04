import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Motion — single source of truth for all animations in EduMeet.
//
// Rules:
//   • fast   150ms  – hover tints, icon state swaps, badge pops
//   • base   250ms  – press scale, page fade, card lift, input focus glow
//   • slow   400ms  – screen entrance, count-up, stagger sequences
//   • stagger 60ms  – per-item delay for lists / grids
//
// Curves:
//   • standard  easeOutCubic  – default for everything
//   • emphasized easeOutBack  – sparingly: dialogs, badge pops, success icons
//   • inOut     easeInOut     – symmetric: progress bars, loading states
//
// NEVER use bouncy springs on educational UI — motion should be felt, not noticed.
// ─────────────────────────────────────────────────────────────────────────────

class Motion {
  Motion._();

  // ── Durations ────────────────────────────────────────────────────────────
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration base = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 400);
  static const Duration stagger = Duration(milliseconds: 60);

  // ── Curves ───────────────────────────────────────────────────────────────
  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutBack;
  static const Curve inOut = Curves.easeInOut;

  // ── Helpers ──────────────────────────────────────────────────────────────

  /// Returns true when the system / user has requested reduced motion.
  /// Always check this before running non-essential animations.
  static bool reduceMotion(BuildContext context) {
    return MediaQuery.of(context).disableAnimations ||
        PlatformDispatcher.instance.accessibilityFeatures.disableAnimations;
  }

  /// Duration scaled to zero when reduced-motion is on, otherwise returns [d].
  static Duration scale(BuildContext context, Duration d) =>
      reduceMotion(context) ? Duration.zero : d;

  // ── Page transition builder (use in go_router CustomTransitionPage) ───────
  static Widget fadeSlideTransition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (reduceMotion(context)) return child;
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: standard),
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.03),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: standard)),
        child: child,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PressableScale — universal tap feedback widget.
//
// Wraps any tappable so it scales down to 0.97 on press and springs back.
// Respects reduced-motion (instant state change).
// ─────────────────────────────────────────────────────────────────────────────

class PressableScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final bool enabled;

  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.97,
    this.enabled = true,
  });

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (!widget.enabled) return;
    if (_pressed == v) return;
    setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = Motion.reduceMotion(context);
    final scale = (_pressed && !reduce) ? widget.pressedScale : 1.0;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.enabled ? widget.onTap : null,
      onLongPress: widget.enabled ? widget.onLongPress : null,
      child: AnimatedScale(
        scale: scale,
        duration: reduce ? Duration.zero : Motion.base,
        curve: Motion.standard,
        child: widget.child,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CountUpText — animates a numeric value from 0 → target on build.
// ─────────────────────────────────────────────────────────────────────────────

class CountUpText extends StatelessWidget {
  final int value;
  final TextStyle? style;
  final String Function(int)? formatter;

  const CountUpText({
    super.key,
    required this.value,
    this.style,
    this.formatter,
  });

  @override
  Widget build(BuildContext context) {
    if (Motion.reduceMotion(context)) {
      return Text(
        formatter != null ? formatter!(value) : value.toString(),
        style: style,
      );
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: Motion.slow,
      curve: Motion.standard,
      builder: (_, v, __) {
        final display = v.toInt();
        return Text(
          formatter != null ? formatter!(display) : display.toString(),
          style: style,
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// AnimatedNavIndicator — sliding selection pill for nav items.
// ─────────────────────────────────────────────────────────────────────────────

class AnimatedNavIndicator extends StatelessWidget {
  final bool active;
  final Color color;
  final BorderRadius radius;

  const AnimatedNavIndicator({
    super.key,
    required this.active,
    required this.color,
    this.radius = const BorderRadius.all(Radius.circular(6)),
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: Motion.base,
      curve: Motion.standard,
      height: 3,
      width: active ? 20 : 0,
      decoration: BoxDecoration(
        color: color,
        borderRadius: radius,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FadeSlideIn — convenience wrapper for entrance animations.
// ─────────────────────────────────────────────────────────────────────────────

class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final Duration delay;
  final double slideBegin;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.slideBegin = 0.12,
  });

  @override
  Widget build(BuildContext context) {
    if (Motion.reduceMotion(context)) return child;
    // Delegate to flutter_animate via extension
    return _FadeSlideInImpl(
        child: child, delay: delay, slideBegin: slideBegin);
  }
}

class _FadeSlideInImpl extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final double slideBegin;
  const _FadeSlideInImpl(
      {required this.child,
      required this.delay,
      required this.slideBegin});

  @override
  State<_FadeSlideInImpl> createState() => _FadeSlideInImplState();
}

class _FadeSlideInImplState extends State<_FadeSlideInImpl>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: Motion.slow);
    _opacity = CurvedAnimation(parent: _ctrl, curve: Motion.standard);
    _slide = Tween<Offset>(
      begin: Offset(0, widget.slideBegin),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Motion.standard));

    Future.delayed(widget.delay, () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}
