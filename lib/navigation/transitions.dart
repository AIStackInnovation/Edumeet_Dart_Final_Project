import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../theme/motion.dart';

CustomTransitionPage<T> slideUpPage<T>({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  final bool reduce = Motion.reduceMotion(context);
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 320),
    reverseTransitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 260),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (reduce) return child;
      final opacity = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      final slide = Tween<Offset>(
        begin: const Offset(0, 0.06),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));

      return FadeTransition(
        opacity: opacity,
        child: SlideTransition(
          position: slide,
          child: child,
        ),
      );
    },
  );
}

CustomTransitionPage<T> slideRightPage<T>({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  final bool reduce = Motion.reduceMotion(context);
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 320),
    reverseTransitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 260),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (reduce) return child;
      final opacity = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      final slide = Tween<Offset>(
        begin: const Offset(0.08, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));

      return FadeTransition(
        opacity: opacity,
        child: SlideTransition(
          position: slide,
          child: child,
        ),
      );
    },
  );
}

CustomTransitionPage<T> fadeThroughPage<T>({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  final bool reduce = Motion.reduceMotion(context);
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 200),
    reverseTransitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (reduce) return child;
      final opacity = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      final scale = Tween<double>(
        begin: 0.98,
        end: 1.0,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));

      return FadeTransition(
        opacity: opacity,
        child: ScaleTransition(
          scale: scale,
          child: child,
        ),
      );
    },
  );
}

CustomTransitionPage<T> liveClassroomTransitionPage<T>({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  final bool reduce = Motion.reduceMotion(context);
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 250),
    reverseTransitionDuration: Duration.zero,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (reduce) return child;
      final opacity = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      final slide = Tween<Offset>(
        begin: const Offset(0, 0.06),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));

      return FadeTransition(
        opacity: opacity,
        child: SlideTransition(
          position: slide,
          child: child,
        ),
      );
    },
  );
}
