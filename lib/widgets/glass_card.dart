import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double? radius;
  final List<BoxShadow>? boxShadow;
  final BoxBorder? border;
  final Clip clipBehavior;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius,
    this.boxShadow,
    this.border,
    this.clipBehavior = Clip.antiAlias,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveRadius = radius ?? AppRadius.lg; // Defaults to 16px radius
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final cardColor = isDark
        ? AppColors.darkSurface.withAlpha(220) // Glass-like dark surface
        : Colors.white.withAlpha(210); // Glass-like white surface

    final borderColor = isDark
        ? AppColors.darkBorder
        : AppColors.border;

    final defaultShadows = isDark
        ? [
            const BoxShadow(
              color: Colors.black26,
              blurRadius: 12,
              offset: Offset(0, 4),
            )
          ]
        : [
            BoxShadow(
              color: const Color(0xFF0F172A).withAlpha(15), // ~6% opacity
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(effectiveRadius),
      clipBehavior: clipBehavior,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(effectiveRadius),
            border: border ?? Border.all(color: borderColor, width: 1.0),
            boxShadow: boxShadow ?? defaultShadows,
          ),
          child: child,
        ),
      ),
    );
  }
}
