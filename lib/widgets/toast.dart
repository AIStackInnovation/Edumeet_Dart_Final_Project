import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_theme.dart';

enum ToastType { success, error, info }

class ToastItem {
  final int id;
  final String message;
  final ToastType type;
  ToastItem(this.id, this.message, this.type);
}

/// Global toast controller — ported from components/ui/Toast.tsx.
/// Auto-dismisses after 3800ms, rendered top-right.
class ToastController extends ChangeNotifier {
  final List<ToastItem> items = [];
  int _seq = 0;

  void _add(String message, ToastType type) {
    final id = _seq++;
    items.add(ToastItem(id, message, type));
    notifyListeners();
    Future.delayed(const Duration(milliseconds: 3800), () => remove(id));
  }

  void success(String m) => _add(m, ToastType.success);
  void error(String m) => _add(m, ToastType.error);
  void info(String m) => _add(m, ToastType.info);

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
          top: MediaQuery.of(context).padding.top + 12,
          right: 12,
          child: AnimatedBuilder(
            animation: toast,
            builder: (context, _) {
              return Material(
                color: Colors.transparent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final item in toast.items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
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
    late Color accent;
    late IconData icon;
    switch (item.type) {
      case ToastType.success:
        accent = AppColors.green500;
        icon = Icons.check_circle_rounded;
        break;
      case ToastType.error:
        accent = AppColors.red500;
        icon = Icons.error_rounded;
        break;
      case ToastType.info:
        accent = AppColors.brand500;
        icon = Icons.info_rounded;
        break;
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border(left: BorderSide(color: accent, width: 4)),
          boxShadow: AppShadows.card,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: accent, size: 20),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                item.message,
                style: const TextStyle(
                    color: AppColors.ink900,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ).animate().fadeIn(duration: 200.ms).slideX(begin: 0.2, end: 0),
    );
  }
}
