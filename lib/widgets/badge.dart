import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/app_theme.dart';

enum BadgeTone { brand, neutral, success, warning, danger, info }

LinearGradient _badgeGradient(BadgeTone tone) {
  switch (tone) {
    case BadgeTone.brand:   return const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)]);
    case BadgeTone.success: return const LinearGradient(colors: [Color(0xFF22C55E), Color(0xFF16A34A)]);
    case BadgeTone.warning: return const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFF97316)]);
    case BadgeTone.danger:  return const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFEC4899)]);
    case BadgeTone.info:    return const LinearGradient(colors: [Color(0xFF00D4FF), Color(0xFF6366F1)]);
    case BadgeTone.neutral: return const LinearGradient(colors: [Color(0xFF64748B), Color(0xFF475569)]);
  }
}

/// Small pill label — upgraded with colorful gradients, custom icons, and pulsing indicators.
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
    final gradient = _badgeGradient(tone);
    final isLive = label.toUpperCase() == 'LIVE';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: [
          BoxShadow(
            color: gradient.colors.first.withOpacity(0.35),
            blurRadius: 8,
            spreadRadius: -1,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLive)
            Container(
              width: 6,
              height: 6,
              margin: const EdgeInsets.only(right: 6),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .fadeIn(duration: 600.ms)
                .scaleXY(begin: 0.7, end: 1.3, duration: 600.ms)
          else if (icon != null) ...[
            Icon(icon, size: 12, color: Colors.white),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}
