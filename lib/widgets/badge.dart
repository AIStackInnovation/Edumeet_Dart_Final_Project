import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum BadgeTone { brand, neutral, success, warning, danger, info }

/// Small pill label — ported from components/ui/Badge.tsx.
class AppBadge extends StatelessWidget {
  final String label;
  final BadgeTone tone;
  final IconData? icon;

  const AppBadge(
    this.label, {
    super.key,
    this.tone = BadgeTone.brand,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    late Color bg;
    late Color fg;
    switch (tone) {
      case BadgeTone.brand:
        bg = AppColors.brand50;
        fg = AppColors.brand700;
        break;
      case BadgeTone.neutral:
        bg = AppColors.ink100;
        fg = AppColors.ink700;
        break;
      case BadgeTone.success:
        bg = const Color(0xFFDCFCE7);
        fg = const Color(0xFF15803D);
        break;
      case BadgeTone.warning:
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFF92400E);
        break;
      case BadgeTone.danger:
        bg = const Color(0xFFFEE2E2);
        fg = const Color(0xFFB91C1C);
        break;
      case BadgeTone.info:
        bg = const Color(0xFFEDE9FE);
        fg = const Color(0xFF6D28D9);
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
                color: fg, fontSize: 11.5, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
