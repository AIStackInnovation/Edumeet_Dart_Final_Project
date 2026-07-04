import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Refined premium design system with custom brand colors, spacing tokens,
/// shadows, and radius tokens. Uses GoogleFonts.inter.
class AppColors {
  // Brand Colors
  static const primary = Color(0xFF6366F1); // Indigo-500
  static const primaryHover = Color(0xFF4F46E5); // Indigo-600
  
  // Semantic Colors
  static const success = Color(0xFF10B981);
  static const warning = Color(0xFFF59E0B);
  static const error = Color(0xFFEF4444);
  static const info = Color(0xFF38BDF8);

  // Neutrals - Light Theme (Slate scale)
  static const background = Color(0xFFF8FAFC);
  static const surface = Color(0xFFFFFFFF);
  static const card = Color(0xFFFFFFFF);
  static const border = Color(0xFFE2E8F0);
  static const textPrimary = Color(0xFF0F172A);
  static const textSecondary = Color(0xFF64748B);

  // Neutrals - Dark Theme
  static const darkBackground = Color(0xFF0B0F19);
  static const darkSurface = Color(0xFF1E293B);
  static const darkCard = Color(0xFF1E293B);
  static const darkBorder = Color(0xFF334155);
  static const darkTextPrimary = Color(0xFFF8FAFC);
  static const darkTextSecondary = Color(0xFF94A3B8);

  // Legacy mappings for compatibility
  static const primaryNavy = textPrimary;
  static const primaryBlue = primary;
  static const hoverNavy = primaryHover;
  static const hoverBlue = Color(0xFF818CF8);
  static const canvas = background;
  static const line = border;
  static const darkCanvas = darkBackground;
  static const darkLine = darkBorder;

  static const brand50  = Color(0xFFEEF2FF);
  static const brand100 = Color(0xFFE0E7FF);
  static const brand200 = Color(0xFFC7D2FE);
  static const brand300 = Color(0xFFA5B4FC);
  static const brand400 = Color(0xFF818CF8);
  static const brand500 = primary;
  static const brand600 = primaryHover;
  static const brand700 = Color(0xFF4338CA);
  static const brand800 = Color(0xFF3730A3);
  static const brand900 = Color(0xFF312E81);

  static const ink50  = Color(0xFFF8FAFC);
  static const ink100 = Color(0xFFF1F5F9);
  static const ink200 = Color(0xFFE2E8F0);
  static const ink300 = Color(0xFFCBD5E1);
  static const ink400 = Color(0xFF94A3B8);
  static const ink500 = textSecondary;
  static const ink600 = Color(0xFF475569);
  static const ink700 = Color(0xFF334155);
  static const ink800 = Color(0xFF1E293B);
  static const ink900 = textPrimary;
  static const ink950 = Color(0xFF0F172A);

  static const green500 = success;
  static const amber400 = warning;
  static const amber500 = warning;
  static const red500 = error;
  static const orange = Color(0xFFF97316);
  static const violet500 = Color(0xFF8B5CF6);
  static const purple500 = Color(0xFFA855F7);

  // Context resolvers
  static Color canvasOf(BuildContext context) =>
      Theme.of(context).scaffoldBackgroundColor;

  static Color surfaceOf(BuildContext context) =>
      Theme.of(context).colorScheme.surface;

  static Color lineOf(BuildContext context) =>
      Theme.of(context).dividerColor;

  static Color primaryTextOf(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkTextPrimary
        : textPrimary;
  }

  static Color secondaryTextOf(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkTextSecondary
        : textSecondary;
  }
}

// ── Spacing Tokens ───────────────────────────────────────────────────────────
class AppSpacing {
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;
  static const double xxxl = 48.0;
  static const double giant = 64.0;
}

// ── Radii Tokens ──────────────────────────────────────────────────────────────
class AppRadius {
  static const double sm = 8.0;
  static const double md = 12.0; // inputs / buttons
  static const double lg = 16.0; // cards
  static const double xl = 20.0;
  static const double xl2 = 24.0; // modals / sheets
  static const double pill = 999.0;
}

// ── Gradients ────────────────────────────────────────────────────────────────
const g1 = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [AppColors.primary, Color(0xFF8B5CF6), Color(0xFFA855F7)],
);

const g2 = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF8B5CF6), Color(0xFFA855F7)],
);

const g3 = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF38BDF8), AppColors.primary],
);

Gradient get kBrandGradient => g1;

// ── Shadows ──────────────────────────────────────────────────────────────────
class AppShadows {
  static List<BoxShadow> get card {
    return const [
      BoxShadow(
        color: Color(0x0A0F172A), // ~6% opacity
        blurRadius: 16,
        offset: Offset(0, 2),
      ),
      BoxShadow(
        color: Color(0x0E0F172A), // ~9% opacity
        blurRadius: 32,
        offset: Offset(0, 8),
      ),
    ];
  }

  static List<BoxShadow> get cardHover {
    return const [
      BoxShadow(
        color: Color(0x120F172A), // ~11% opacity
        blurRadius: 24,
        offset: Offset(0, 4),
      ),
      BoxShadow(
        color: Color(0x180F172A), // ~15% opacity
        blurRadius: 40,
        offset: Offset(0, 16),
      ),
    ];
  }

  static List<BoxShadow> get glow => const [
        BoxShadow(
          color: Color(0x226366F1), // subtle indigo glow
          blurRadius: 24,
          spreadRadius: -2,
          offset: Offset(0, 8),
        ),
      ];

  static List<BoxShadow> get glowNavy => const [
        BoxShadow(
          color: Color(0x0F0F172A),
          blurRadius: 24,
          spreadRadius: -4,
          offset: Offset(0, 8),
        ),
      ];
}

// ── Theme Config ─────────────────────────────────────────────────────────────
class AppTheme {
  static ThemeData get light {
    final base = ThemeData.light(useMaterial3: true);

    final textTheme = GoogleFonts.interTextTheme(base.textTheme).apply(
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
    ).copyWith(
      displayLarge:  GoogleFonts.inter(fontWeight: FontWeight.w800, color: AppColors.textPrimary),
      displayMedium: GoogleFonts.inter(fontWeight: FontWeight.w800, color: AppColors.textPrimary),
      displaySmall:  GoogleFonts.inter(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
      headlineLarge: GoogleFonts.inter(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
      headlineMedium:GoogleFonts.inter(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
      headlineSmall: GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
      titleLarge:    GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
      titleMedium:   GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
      titleSmall:    GoogleFonts.inter(fontWeight: FontWeight.w500, color: AppColors.textPrimary),
      bodyLarge:     GoogleFonts.inter(fontWeight: FontWeight.w500, color: AppColors.textPrimary),
      bodyMedium:    GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.textSecondary),
      bodySmall:     GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.textSecondary),
      labelLarge:    GoogleFonts.inter(fontWeight: FontWeight.w500, color: AppColors.textPrimary),
      labelMedium:   GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.textSecondary),
      labelSmall:    GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.textSecondary),
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      textTheme: textTheme,
      colorScheme: base.colorScheme.copyWith(
        primary:   AppColors.primary,
        secondary: Color(0xFF8B5CF6),
        surface:   AppColors.surface,
        error:     AppColors.error,
        brightness: Brightness.light,
      ),
      dividerColor: AppColors.border,
      cardColor: AppColors.card,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.primary,
        labelStyle: GoogleFonts.inter(fontWeight: FontWeight.w600),
        side: const BorderSide(color: AppColors.border),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.background,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.error, width: 2),
        ),
        hintStyle: const TextStyle(color: AppColors.textSecondary),
        labelStyle: const TextStyle(color: AppColors.textSecondary),
      ),
    );
  }

  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: true);

    final textTheme = GoogleFonts.interTextTheme(base.textTheme).apply(
      bodyColor: AppColors.darkTextPrimary,
      displayColor: AppColors.darkTextPrimary,
    ).copyWith(
      displayLarge:  GoogleFonts.inter(fontWeight: FontWeight.w800, color: AppColors.darkTextPrimary),
      displayMedium: GoogleFonts.inter(fontWeight: FontWeight.w800, color: AppColors.darkTextPrimary),
      displaySmall:  GoogleFonts.inter(fontWeight: FontWeight.w700, color: AppColors.darkTextPrimary),
      headlineLarge: GoogleFonts.inter(fontWeight: FontWeight.w700, color: AppColors.darkTextPrimary),
      headlineMedium:GoogleFonts.inter(fontWeight: FontWeight.w700, color: AppColors.darkTextPrimary),
      headlineSmall: GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppColors.darkTextPrimary),
      titleLarge:    GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppColors.darkTextPrimary),
      titleMedium:   GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppColors.darkTextPrimary),
      titleSmall:    GoogleFonts.inter(fontWeight: FontWeight.w500, color: AppColors.darkTextPrimary),
      bodyLarge:     GoogleFonts.inter(fontWeight: FontWeight.w500, color: AppColors.darkTextPrimary),
      bodyMedium:    GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.darkTextSecondary),
      bodySmall:     GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.darkTextSecondary),
      labelLarge:    GoogleFonts.inter(fontWeight: FontWeight.w500, color: AppColors.darkTextPrimary),
      labelMedium:   GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.darkTextSecondary),
      labelSmall:    GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.darkTextSecondary),
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.darkBackground,
      textTheme: textTheme,
      colorScheme: base.colorScheme.copyWith(
        primary:   AppColors.primary,
        secondary: Color(0xFF8B5CF6),
        surface:   AppColors.darkSurface,
        error:     AppColors.error,
        brightness: Brightness.dark,
      ),
      dividerColor: AppColors.darkBorder,
      cardColor: AppColors.darkCard,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkSurface,
        foregroundColor: AppColors.darkTextPrimary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      chipTheme: const ChipThemeData(
        backgroundColor: AppColors.darkSurface,
        selectedColor: AppColors.primary,
        side: BorderSide(color: AppColors.darkBorder),
        shape: StadiumBorder(),
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.error, width: 2),
        ),
        hintStyle: const TextStyle(color: AppColors.darkTextSecondary),
        labelStyle: const TextStyle(color: AppColors.darkTextSecondary),
      ),
    );
  }
}
