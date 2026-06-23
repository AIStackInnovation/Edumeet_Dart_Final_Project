import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Color palette ported 1:1 from tailwind.config.js.
class AppColors {
  // Brand (indigo) scale
  static const brand50 = Color(0xFFEEF2FF);
  static const brand100 = Color(0xFFE0E7FF);
  static const brand200 = Color(0xFFC7D2FE);
  static const brand300 = Color(0xFFA5B4FC);
  static const brand400 = Color(0xFF818CF8);
  static const brand500 = Color(0xFF6366F1);
  static const brand600 = Color(0xFF4F46E5);
  static const brand700 = Color(0xFF4338CA);
  static const brand800 = Color(0xFF3730A3);
  static const brand900 = Color(0xFF312E81);

  // Surfaces
  static const canvas = Color(0xFFF6F7FB);
  static const surface = Color(0xFFFFFFFF);
  static const line = Color(0xFFE8EBF2);

  // Ink (slate) scale
  static const ink50 = Color(0xFFF8FAFC);
  static const ink100 = Color(0xFFF1F5F9);
  static const ink200 = Color(0xFFE2E8F0);
  static const ink300 = Color(0xFFCBD5E1);
  static const ink400 = Color(0xFF94A3B8);
  static const ink500 = Color(0xFF64748B);
  static const ink600 = Color(0xFF475569);
  static const ink700 = Color(0xFF334155);
  static const ink800 = Color(0xFF1E293B);
  static const ink900 = Color(0xFF0F172A);
  static const ink950 = Color(0xFF020617);

  // Accent helpers used across the app
  static const violet500 = Color(0xFF8B5CF6);
  static const purple500 = Color(0xFFA855F7);
  static const amber400 = Color(0xFFFBBF24);
  static const amber500 = Color(0xFFF59E0B);
  static const green500 = Color(0xFF22C55E);
  static const red500 = Color(0xFFEF4444);
  static const orange = Color(0xFFF97316);
}

/// Brand gradient (`.gradient-bg` / `.gradient-text`): 135deg indigo→violet→purple.
const kBrandGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [AppColors.brand500, AppColors.violet500, AppColors.purple500],
);

/// Shadows ported from the Tailwind theme.
class AppShadows {
  static const card = [
    BoxShadow(color: Color(0x0A101828), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0F101828), blurRadius: 16, offset: Offset(0, 4)),
  ];
  static const cardHover = [
    BoxShadow(color: Color(0x14101828), blurRadius: 24, offset: Offset(0, 12)),
  ];
  static const glow = [
    BoxShadow(color: Color(0x406366F1), blurRadius: 30, offset: Offset(0, 8)),
  ];
}

class AppRadius {
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xl2 = 24.0;
  static const pill = 999.0;
}

class AppTheme {
  static ThemeData get light {
    final base = ThemeData.light(useMaterial3: true);
    final textTheme = GoogleFonts.interTextTheme(base.textTheme).apply(
      bodyColor: AppColors.ink900,
      displayColor: AppColors.ink900,
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.canvas,
      textTheme: textTheme,
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.brand600,
        secondary: AppColors.violet500,
        surface: AppColors.surface,
        error: AppColors.red500,
      ),
      dividerColor: AppColors.line,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink900,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.brand500, width: 1.6),
        ),
      ),
    );
  }
}
