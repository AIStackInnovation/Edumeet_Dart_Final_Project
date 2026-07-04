import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_theme.dart';
import '../theme/motion.dart';

/// Labeled text field with animated focus border + error shake.
class AppInput extends StatefulWidget {
  final String? label;
  final String? hint;
  final String? errorText;
  final TextEditingController? controller;
  final bool obscureText;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final int maxLines;
  final Widget? prefix;
  final Widget? suffix;
  final bool enabled;
  final String? initialValue;

  const AppInput({
    super.key,
    this.label,
    this.hint,
    this.errorText,
    this.controller,
    this.obscureText = false,
    this.keyboardType,
    this.onChanged,
    this.onSubmitted,
    this.maxLines = 1,
    this.prefix,
    this.suffix,
    this.enabled = true,
    this.initialValue,
  });

  @override
  State<AppInput> createState() => _AppInputState();
}

class _AppInputState extends State<AppInput> {
  final FocusNode _focus = FocusNode();
  bool _focused = false;
  String? _prevError;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    setState(() => _focused = _focus.hasFocus);
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChange);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;
    final errorChanged = hasError && widget.errorText != _prevError;
    if (errorChanged) _prevError = widget.errorText;

    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget field = AnimatedContainer(
      duration: 150.ms,
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: hasError
              ? AppColors.error
              : (_focused ? AppColors.primary : (isDark ? AppColors.darkBorder : AppColors.border)),
          width: _focused || hasError ? 2.0 : 1.0,
        ),
        boxShadow: _focused && !hasError
            ? [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.08),
                  blurRadius: 8,
                  spreadRadius: 1,
                )
              ]
            : hasError
                ? [
                    BoxShadow(
                      color: AppColors.error.withOpacity(0.08),
                      blurRadius: 8,
                      spreadRadius: 1,
                    )
                  ]
                : null,
      ),
      child: TextFormField(
        focusNode: _focus,
        controller: widget.controller,
        initialValue: widget.controller == null ? widget.initialValue : null,
        obscureText: widget.obscureText,
        keyboardType: widget.keyboardType,
        onChanged: widget.onChanged,
        onFieldSubmitted: widget.onSubmitted,
        maxLines: widget.obscureText ? 1 : widget.maxLines,
        enabled: widget.enabled,
        style: TextStyle(
          fontSize: 14.5,
          color: isDark ? Colors.white : AppColors.textPrimary,
          fontWeight: FontWeight.w400,
        ),
        decoration: InputDecoration(
          labelText: widget.label,
          hintText: widget.hint,
          errorText: widget.errorText,
          errorStyle: const TextStyle(color: AppColors.error, fontSize: 12),
          prefixIcon: widget.prefix,
          suffixIcon: widget.suffix,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          hintStyle: TextStyle(color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
          labelStyle: TextStyle(
            color: _focused
                ? AppColors.primary
                : hasError
                    ? AppColors.error
                    : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
          ),
          floatingLabelStyle: TextStyle(
            color: _focused
                ? AppColors.primary
                : hasError
                    ? AppColors.error
                    : (isDark ? Colors.white : AppColors.textPrimary),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );

    if (errorChanged && !Motion.reduceMotion(context)) {
      field = field
          .animate()
          .shake(
            hz: 4,
            duration: Motion.slow,
            offset: const Offset(6, 0),
          );
    }

    return field;
  }
}
