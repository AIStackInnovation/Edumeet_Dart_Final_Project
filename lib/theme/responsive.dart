import 'dart:math' as math;

import 'package:flutter/widgets.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Screen-size enum
// ─────────────────────────────────────────────────────────────────────────────

enum ScreenSize { mobile, tablet, desktop, ultrawide }

// ─────────────────────────────────────────────────────────────────────────────
// Breakpoint resolver
// ─────────────────────────────────────────────────────────────────────────────

/// Returns the [ScreenSize] for the given [BuildContext] based on
/// [MediaQuery] logical width.
///
/// Thresholds (logical px):
///   mobile    <  600
///   tablet    600 – 1023
///   desktop  1024 – 1439
///   ultrawide >= 1440
ScreenSize sizeOf(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  if (w < 600) return ScreenSize.mobile;
  if (w < 1024) return ScreenSize.tablet;
  if (w < 1440) return ScreenSize.desktop;
  return ScreenSize.ultrawide;
}

// ─────────────────────────────────────────────────────────────────────────────
// Value picker
// ─────────────────────────────────────────────────────────────────────────────

/// Pick a value per breakpoint, with graceful cascade fallbacks:
///   ultrawide → desktop → tablet → mobile.
T responsive<T>(
  BuildContext context, {
  required T mobile,
  T? tablet,
  T? desktop,
  T? ultrawide,
}) {
  switch (sizeOf(context)) {
    case ScreenSize.ultrawide:
      return ultrawide ?? desktop ?? tablet ?? mobile;
    case ScreenSize.desktop:
      return desktop ?? tablet ?? mobile;
    case ScreenSize.tablet:
      return tablet ?? mobile;
    case ScreenSize.mobile:
      return mobile;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ResponsiveBuilder widget
// ─────────────────────────────────────────────────────────────────────────────

/// Wraps [LayoutBuilder] and exposes [ScreenSize] so any subtree can
/// switch layouts by available width — not by device type.
///
/// Uses `constraints.maxWidth` so it works correctly inside sidebars,
/// dialogs, sheets, and split views.
class ResponsiveBuilder extends StatelessWidget {
  final Widget Function(BuildContext, ScreenSize, BoxConstraints) builder;

  const ResponsiveBuilder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final ScreenSize size;
        if (w < 600) {
          size = ScreenSize.mobile;
        } else if (w < 1024) {
          size = ScreenSize.tablet;
        } else if (w < 1440) {
          size = ScreenSize.desktop;
        } else {
          size = ScreenSize.ultrawide;
        }
        return builder(context, size, constraints);
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Layout constants
// ─────────────────────────────────────────────────────────────────────────────

/// Maximum width for main content area (centered on wide screens).
const double kContentMaxWidth = 1200.0;

/// Maximum width for narrow centered cards (auth, dialogs).
const double kCardMaxWidth = 480.0;

/// Fixed-width sidebar on desktop/ultrawide.
const double kSidebarWidth = 220.0;

// ─────────────────────────────────────────────────────────────────────────────
// Helpers
// ─────────────────────────────────────────────────────────────────────────────

/// Screen-adaptive horizontal + vertical padding.
EdgeInsets responsivePadding(BuildContext context) {
  return responsive(
    context,
    mobile: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
    tablet: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
    desktop: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
  );
}

/// Returns the number of grid columns appropriate for the available width.
/// Designed to be used inside [LayoutBuilder] / [ResponsiveBuilder].
int gridColumns(double availableWidth) {
  if (availableWidth < 600) return 1;
  if (availableWidth < 1024) return 2;
  if (availableWidth < 1440) return 3;
  return 4;
}

/// Clamp a card width so it fills mobile but is bounded on larger screens.
double cardMaxWidth(BuildContext context) {
  final screenW = MediaQuery.sizeOf(context).width;
  return math.max(0.0, math.min(kCardMaxWidth, screenW - 48));
}

/// Responsive heading font size.
double headingFontSize(BuildContext context) {
  return responsive(
    context,
    mobile: 26.0,
    tablet: 34.0,
    desktop: 40.0,
    ultrawide: 44.0,
  );
}

/// Responsive sub-heading font size.
double subheadingFontSize(BuildContext context) {
  return responsive(
    context,
    mobile: 14.0,
    tablet: 15.0,
    desktop: 17.0,
  );
}
