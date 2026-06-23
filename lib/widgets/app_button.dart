import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'spinner.dart';

enum ButtonVariant { primary, secondary, danger, ghost }

enum ButtonSize { sm, md, lg }

/// Button — ported from components/ui/Button.tsx (variants + sizes + loading).
class AppButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final ButtonVariant variant;
  final ButtonSize size;
  final bool loading;
  final bool fullWidth;
  final IconData? icon;

  const AppButton({
    super.key,
    required this.child,
    this.onPressed,
    this.variant = ButtonVariant.primary,
    this.size = ButtonSize.md,
    this.loading = false,
    this.fullWidth = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null || loading;

    EdgeInsets padding;
    double fontSize;
    switch (size) {
      case ButtonSize.sm:
        padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 8);
        fontSize = 13;
        break;
      case ButtonSize.lg:
        padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 15);
        fontSize = 16;
        break;
      case ButtonSize.md:
        padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 12);
        fontSize = 14.5;
    }

    Color? bg;
    Gradient? gradient;
    Color fg;
    BoxBorder? border;
    List<BoxShadow>? shadow;
    switch (variant) {
      case ButtonVariant.primary:
        gradient = kBrandGradient;
        fg = Colors.white;
        shadow = AppShadows.glow;
        break;
      case ButtonVariant.secondary:
        bg = AppColors.surface;
        fg = AppColors.ink900;
        border = Border.all(color: AppColors.line);
        break;
      case ButtonVariant.danger:
        bg = AppColors.red500;
        fg = Colors.white;
        break;
      case ButtonVariant.ghost:
        bg = Colors.transparent;
        fg = AppColors.ink700;
        break;
    }

    Widget content = Row(
      mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading) ...[
          Spinner(size: fontSize, color: fg, strokeWidth: 2),
          const SizedBox(width: 8),
        ] else if (icon != null) ...[
          Icon(icon, size: fontSize + 2, color: fg),
          const SizedBox(width: 8),
        ],
        DefaultTextStyle.merge(
          style: TextStyle(
              color: fg, fontSize: fontSize, fontWeight: FontWeight.w600),
          child: child,
        ),
      ],
    );

    return Opacity(
      opacity: disabled ? 0.6 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: disabled ? null : onPressed,
          child: Ink(
            padding: padding,
            decoration: BoxDecoration(
              color: bg,
              gradient: gradient,
              border: border,
              borderRadius: BorderRadius.circular(AppRadius.md),
              boxShadow: disabled ? null : shadow,
            ),
            child: Center(widthFactor: fullWidth ? null : 1, child: content),
          ),
        ),
      ),
    );
  }
}
