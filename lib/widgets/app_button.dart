import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../services/sound_service.dart';

import '../theme/app_theme.dart';
import '../theme/motion.dart';
import 'spinner.dart';

enum ButtonVariant { primary, secondary, danger, ghost, confirm, cancel }

enum ButtonSize { sm, md, lg }

/// Premium animated button adhering to design system.
class AppButton extends StatefulWidget {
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
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> with SingleTickerProviderStateMixin {
  bool _hover = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null || widget.loading;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // ── Heights and Font Sizes ───────────────────────────────────────────────
    double height;
    EdgeInsets padding;
    double fontSize;
    switch (widget.size) {
      case ButtonSize.sm:
        height = 36.0;
        padding = const EdgeInsets.symmetric(horizontal: 12);
        fontSize = 13.0;
        break;
      case ButtonSize.md:
        height = 44.0;
        padding = const EdgeInsets.symmetric(horizontal: 16);
        fontSize = 14.5;
        break;
      case ButtonSize.lg:
        height = 52.0;
        padding = const EdgeInsets.symmetric(horizontal: 24);
        fontSize = 16.0;
        break;
    }

    // ── Variant Styles ───────────────────────────────────────────────────────
    Color? bg;
    Gradient? gradient;
    Color fg;
    BoxBorder? border;
    List<BoxShadow>? shadow;

    switch (widget.variant) {
      case ButtonVariant.primary:
        gradient = kBrandGradient;
        fg = Colors.white;
        shadow = disabled ? null : (_hover ? AppShadows.glow : AppShadows.card);
        if (_hover && !disabled) {
          gradient = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF4F46E5), Color(0xFF7C3AED), Color(0xFF9333EA)],
          );
        }
        break;

      case ButtonVariant.secondary:
        bg = isDark ? AppColors.darkSurface : Colors.white;
        fg = isDark ? Colors.white : AppColors.textPrimary;
        border = Border.all(
          color: _hover && !disabled
              ? AppColors.primary
              : (isDark ? AppColors.darkBorder : AppColors.border),
          width: 1.0,
        );
        if (_hover && !disabled) {
          bg = isDark ? Colors.white.withOpacity(0.05) : AppColors.background;
        }
        shadow = disabled ? null : AppShadows.card;
        break;

      case ButtonVariant.ghost:
        bg = _hover && !disabled
            ? (isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFF1F5F9))
            : Colors.transparent;
        fg = isDark ? Colors.white70 : AppColors.textSecondary;
        break;

      case ButtonVariant.danger:
        bg = _hover && !disabled ? const Color(0xFFDC2626) : AppColors.error;
        fg = Colors.white;
        shadow = disabled ? null : AppShadows.card;
        break;

      // ── NEW: Confirm — green filled (Publish, Submit, Save, Create) ─────────
      case ButtonVariant.confirm:
        const confirmGreen = Color(0xFF16A34A);
        const confirmHover = Color(0xFF15803D);
        bg = _hover && !disabled ? confirmHover : confirmGreen;
        fg = Colors.white;
        shadow = disabled ? null : [
          const BoxShadow(
            color: Color(0x3016A34A),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ];
        break;

      // ── NEW: Cancel — red outlined (Cancel, Back w/ loss warning) ──────────
      case ButtonVariant.cancel:
        const cancelRed = Color(0xFFDC2626);
        bg = _hover && !disabled
            ? cancelRed.withOpacity(0.06)
            : Colors.transparent;
        fg = cancelRed;
        border = Border.all(
          color: _hover && !disabled ? cancelRed : cancelRed.withOpacity(0.7),
          width: 1.5,
        );
        break;
    }


    // ── Content ──────────────────────────────────────────────────────────────
    Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading) ...[
          SizedBox(
            width: fontSize,
            height: fontSize,
            child: Spinner(size: fontSize, color: fg, strokeWidth: 1.5),
          ),
          const SizedBox(width: 8),
        ] else if (widget.icon != null) ...[
          Icon(widget.icon, size: fontSize + 2, color: fg),
          const SizedBox(width: 8),
        ],
        AnimatedSize(
          duration: 150.ms,
          curve: Curves.easeInOut,
          child: DefaultTextStyle.merge(
            style: TextStyle(
              color: fg,
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
            ),
            child: widget.child,
          ),
        ),
      ],
    );

    final scale = _pressed ? 0.97 : 1.0;

    return Semantics(
      button: true,
      enabled: !disabled,
      child: Opacity(
        opacity: disabled ? 0.6 : 1.0,
        child: MouseRegion(
          cursor: disabled ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() {
            _hover = false;
            _pressed = false;
          }),
          child: GestureDetector(
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: disabled
                ? null
                : () {
                    SoundService.playClick();
                    widget.onPressed?.call();
                  },
            child: AnimatedScale(
              scale: scale,
              duration: 150.ms,
              curve: Curves.easeInOut,
              child: Container(
                height: height,
                width: widget.fullWidth ? double.infinity : null,
                padding: padding,
                decoration: BoxDecoration(
                  color: bg,
                  gradient: gradient,
                  border: border,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  boxShadow: shadow,
                ),
                child: Center(
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
