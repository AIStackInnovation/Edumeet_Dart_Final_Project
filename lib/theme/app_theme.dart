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
  static const darkBackground = Color(0xFF0B0F1A);
  static const darkSurface = Color(0xFF151A28);
  static const darkCard = Color(0xFF151A28);
  static const darkBorder = Color(0xFF2A3247);
  static const darkTextPrimary = Color(0xFFE5E9F2);
  static const darkTextSecondary = Color(0xFF94A3B8);
  static const darkElevatedSurface = Color(0xFF1C2333);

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
      Theme.of(context).brightness == Brightness.dark
          ? darkSurface
          : surface;

  static Color cardOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkCard
          : card;

  static Color elevatedSurfaceOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkElevatedSurface
          : surface;

  static Color borderOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkBorder
          : border;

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

  // Adaptive status colors (Success, Warning, Error)
  static Color successOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF34D399)
          : const Color(0xFF10B981);

  static Color successContainerOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0x1534D399)
          : const Color(0x1510B981);

  static Color warningOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFFFBBF24)
          : const Color(0xFFF59E0B);

  static Color warningContainerOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0x15FBBF24)
          : const Color(0x15F59E0B);

  static Color errorOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFFF87171)
          : const Color(0xFFEF4444);

  static Color errorContainerOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0x15F87171)
          : const Color(0x15EF4444);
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
      displayLarge:  GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800, color: AppColors.textPrimary, letterSpacing: -0.5),
      displayMedium: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800, color: AppColors.textPrimary, letterSpacing: -0.5),
      displaySmall:  GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700, color: AppColors.textPrimary, letterSpacing: -0.5),
      headlineLarge: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700, color: AppColors.textPrimary, letterSpacing: -0.5),
      headlineMedium:GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700, color: AppColors.textPrimary, letterSpacing: -0.5),
      headlineSmall: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600, color: AppColors.textPrimary, letterSpacing: -0.5),
      titleLarge:    GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppColors.textPrimary, fontSize: 17),
      titleMedium:   GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppColors.textPrimary, fontSize: 15),
      titleSmall:    GoogleFonts.inter(fontWeight: FontWeight.w500, color: AppColors.textPrimary, fontSize: 13),
      bodyLarge:     GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.textPrimary, fontSize: 14.5),
      bodyMedium:    GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.textSecondary, fontSize: 14),
      bodySmall:     GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.textSecondary, fontSize: 12),
      labelLarge:    GoogleFonts.inter(fontWeight: FontWeight.w500, color: AppColors.textPrimary, fontSize: 12.5),
      labelMedium:   GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.textSecondary, fontSize: 11),
      labelSmall:    GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.textSecondary, fontSize: 10),
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      textTheme: textTheme,
      colorScheme: base.colorScheme.copyWith(
        primary:   AppColors.primary,
        secondary: const Color(0xFF8B5CF6),
        surface:   AppColors.surface,
        onSurface: AppColors.textPrimary,
        surfaceContainer: AppColors.surface,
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
        labelStyle: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 12),
        side: const BorderSide(color: AppColors.border),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
      displayLarge:  GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800, color: AppColors.darkTextPrimary, letterSpacing: -0.5),
      displayMedium: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800, color: AppColors.darkTextPrimary, letterSpacing: -0.5),
      displaySmall:  GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700, color: AppColors.darkTextPrimary, letterSpacing: -0.5),
      headlineLarge: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700, color: AppColors.darkTextPrimary, letterSpacing: -0.5),
      headlineMedium:GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700, color: AppColors.darkTextPrimary, letterSpacing: -0.5),
      headlineSmall: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600, color: AppColors.darkTextPrimary, letterSpacing: -0.5),
      titleLarge:    GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppColors.darkTextPrimary, fontSize: 17),
      titleMedium:   GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppColors.darkTextPrimary, fontSize: 15),
      titleSmall:    GoogleFonts.inter(fontWeight: FontWeight.w500, color: AppColors.darkTextPrimary, fontSize: 13),
      bodyLarge:     GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.darkTextPrimary, fontSize: 14.5),
      bodyMedium:    GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.darkTextSecondary, fontSize: 14),
      bodySmall:     GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.darkTextSecondary, fontSize: 12),
      labelLarge:    GoogleFonts.inter(fontWeight: FontWeight.w500, color: AppColors.darkTextPrimary, fontSize: 12.5),
      labelMedium:   GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.darkTextSecondary, fontSize: 11),
      labelSmall:    GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.darkTextSecondary, fontSize: 10),
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.darkBackground,
      textTheme: textTheme,
      colorScheme: base.colorScheme.copyWith(
        primary:   const Color(0xFF818CF8), // brand indigo lightened for dark
        secondary: const Color(0xFF8B5CF6),
        surface:   AppColors.darkSurface,
        onSurface: AppColors.darkTextPrimary,
        surfaceContainer: AppColors.darkElevatedSurface,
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
        selectedColor: Color(0xFF818CF8),
        side: BorderSide(color: AppColors.darkBorder),
        shape: StadiumBorder(),
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
          borderSide: const BorderSide(color: Color(0xFF818CF8), width: 2),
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
