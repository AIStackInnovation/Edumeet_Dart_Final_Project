import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Parse a CSS-ish color string (#rgb, #rrggbb) into a [Color].
Color? parseHexColor(String? value) {
  if (value == null) return null;
  var hex = value.trim();
  if (!hex.startsWith('#')) return null;
  hex = hex.substring(1);
  if (hex.length == 3) {
    hex = hex.split('').map((c) => '$c$c').join();
  }
  if (hex.length == 6) hex = 'FF$hex';
  final intVal = int.tryParse(hex, radix: 16);
  return intVal == null ? null : Color(intVal);
}

/// Circular avatar showing the first initial over [avatarColor]
/// (falls back to the brand gradient). Ported from components/Avatar.tsx.
class Avatar extends StatelessWidget {
  final String name;
  final String? avatarColor;
  final double size;

  const Avatar({
    super.key,
    required this.name,
    this.avatarColor,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    final color = parseHexColor(avatarColor);
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        gradient: color == null ? kBrandGradient : null,
      ),
      child: Text(
        initial,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.42,
        ),
      ),
    );
  }
}
