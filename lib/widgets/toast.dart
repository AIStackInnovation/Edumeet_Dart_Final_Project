import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_theme.dart';
import '../theme/motion.dart';

enum ToastType { success, error, info }

class ToastItem {
  final int id;
  final String message;
  final ToastType type;
  ToastItem(this.id, this.message, this.type);
}

/// Global toast controller — same API as original.
/// Auto-dismisses after 3800ms, rendered bottom-center with glass card.
class ToastController extends ChangeNotifier {
  final List<ToastItem> items = [];
  int _seq = 0;

  void _add(String message, ToastType type,
      {Duration duration = const Duration(milliseconds: 3800)}) {
    final id = _seq++;
    items.add(ToastItem(id, message, type));
    notifyListeners();
    Future.delayed(duration, () => remove(id));
  }

  void success(String m, {Duration duration = const Duration(milliseconds: 3800)}) {
    _add(m, ToastType.success, duration: duration);
  }
  void error(String m, {Duration duration = const Duration(milliseconds: 3800)}) {
    _add(m, ToastType.error, duration: duration);
  }
  void info(String m, {Duration duration = const Duration(milliseconds: 3800)}) =>
      _add(m, ToastType.info, duration: duration);

  void remove(int id) {
    items.removeWhere((e) => e.id == id);
    notifyListeners();
  }
}

/// Global singleton (matches the React `useToast()` ergonomics).
final toast = ToastController();

/// Mounts the toast stack above the app. Wrap the navigator with this via
/// MaterialApp.builder.
class ToastHost extends StatelessWidget {
  final Widget child;
  const ToastHost({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned(
          bottom: MediaQuery.of(context).padding.bottom + 76,
          left: 12,
          right: 12,
          child: AnimatedBuilder(
            animation: toast,
            builder: (context, _) {
              return Material(
                color: Colors.transparent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final item in toast.items)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: _ToastCard(item: item),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ToastCard extends StatelessWidget {
  final ToastItem item;
  const _ToastCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    late Color accent;
    late IconData icon;
    late Color bgColor;
    late Color textColor;
    late Color borderCol;

    switch (item.type) {
      case ToastType.success:
        bgColor = isDark ? const Color(0xFF064E3B) : const Color(0xFFF0FDF4);
        textColor = isDark ? const Color(0xFF34D399) : const Color(0xFF15803D);
        borderCol = const Color(0xFF10B981);
        accent = const Color(0xFF10B981);
        icon = Icons.check_circle_rounded;
        break;
      case ToastType.error:
        bgColor = isDark ? const Color(0xFF450A0A) : const Color(0xFFFEF2F2);
        textColor = isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
        borderCol = const Color(0xFFEF4444);
        accent = const Color(0xFFEF4444);
        icon = Icons.error_rounded;
        break;
      case ToastType.info:
        bgColor = isDark ? const Color(0xFF1E1B4B) : const Color(0xFFEEF2FF);
        textColor = isDark ? const Color(0xFF818CF8) : const Color(0xFF4338CA);
        borderCol = const Color(0xFF6366F1);
        accent = const Color(0xFF6366F1);
        icon = Icons.info_rounded;
        break;
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: bgColor.withOpacity(isDark ? 0.9 : 0.95),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: borderCol.withOpacity(0.4),
                width: 1,
              ),
              boxShadow: AppShadows.cardHover,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: accent, size: 20),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    item.message,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    )
        // Slide up + pop entrance — uses Motion constants
        .animate()
        .scale(
          begin: const Offset(0.8, 0.8),
          end: const Offset(1.0, 1.0),
          duration: Motion.slow,
          curve: Motion.emphasized,
        )
        .fadeIn(duration: Motion.base)
        .slideY(
          begin: 0.3,
          end: 0,
          duration: Motion.slow,
          curve: Motion.standard,
        );
  }
}
