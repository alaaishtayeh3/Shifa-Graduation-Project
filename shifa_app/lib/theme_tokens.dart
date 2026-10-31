import 'package:flutter/material.dart';

/// Semantic colors for Shifa's patient and staff interfaces.
///
/// Existing screens can keep using the legacy constants below while later
/// screen migrations move to the semantic names.
abstract final class ShifaColors {
  static const primary = Color(0xFF16845B);
  static const primaryDark = Color(0xFF116B4A);
  static const onPrimary = Colors.white;
  static const primaryContainer = Color(0xFFEAF6F0);
  static const onPrimaryContainer = Color(0xFF116B4A);

  static const textPrimary = Color(0xFF18352A);
  static const textSecondary = Color(0xFF64756D);
  static const background = Color(0xFFF8FBF9);
  static const surface = Colors.white;
  static const border = Color(0xFFE6EFEA);
  static const borderSubtle = Color(0xFFE8EFEB);
  static const selectedSurface = Color(0xFFEAF6F0);

  static const success = Color(0xFF116B4A);
  static const successContainer = Color(0xFFEAF6F0);
  static const info = Color(0xFF2F6F9B);
  static const infoContainer = Color(0xFFE8F2FB);
  static const warning = Color(0xFF9B5727);
  static const warningContainer = Color(0xFFFFF5E8);
  static const error = Color(0xFFB3463A);
  static const errorContainer = Color(0xFFFDECEA);
  static const rating = Color(0xFFE0A526);
}

/// Typography shared across Arabic and English screens.
///
/// Arial remains the primary family for compatibility with the current UI.
/// The fallback list uses installed system fonts, so no font package or asset is
/// required. Flutter and the platform can continue to fall back for any glyph
/// not present in these families.
abstract final class ShifaTypography {
  static const fontFamily = 'Arial';
  static const fontFamilyFallback = <String>[
    'Noto Sans Arabic',
    'Noto Naskh Arabic',
    'Noto Sans',
    'sans-serif',
  ];

  /// Material 3 size hierarchy with explicit Shifa weights and readable line
  /// heights for Arabic shaping and mixed Arabic/Latin content.
  static const scale = TextTheme(
    displayLarge: TextStyle(fontSize: 57, fontWeight: FontWeight.w400),
    displayMedium: TextStyle(fontSize: 45, fontWeight: FontWeight.w400),
    displaySmall: TextStyle(fontSize: 36, fontWeight: FontWeight.w400),
    headlineLarge: TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
    headlineMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
    headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
    titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
    titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
    titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w400),
    bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w400),
    bodySmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
    labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
  );
}

/// Shared spacing values, in logical pixels.
abstract final class ShifaSpacing {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const xl = 24.0;
  static const xxl = 32.0;
  static const section = 40.0;
}

/// Shared corner radii, in logical pixels.
abstract final class ShifaRadii {
  static const small = 8.0;
  static const control = 14.0;
  static const card = 18.0;
  static const panel = 24.0;
  static const pill = 999.0;
}

/// Existing responsive thresholds consolidated for upcoming screen migrations.
abstract final class ShifaBreakpoints {
  /// Compact cards and narrow content rows.
  static const compact = 520.0;

  /// Two-column home sections and similar medium-width grids.
  static const mediumGrid = 540.0;

  /// Three-column home sections and wider grids.
  static const wideGrid = 850.0;

  /// Patient shell navigation changes from mobile to desktop at this width.
  static const navigation = 760.0;

  /// Authentication pages use their split brand/form layout at this width.
  static const wide = 900.0;

  /// Maximum content width for patient pages on wide displays.
  static const contentMaxWidth = 1120.0;
}

/// Builds the shared light theme without changing navigation or screen layout.
abstract final class ShifaTheme {
  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(seedColor: ShifaColors.primary)
        .copyWith(
          primary: ShifaColors.primary,
          onPrimary: ShifaColors.onPrimary,
          primaryContainer: ShifaColors.primaryContainer,
          onPrimaryContainer: ShifaColors.onPrimaryContainer,
          secondary: ShifaColors.primaryDark,
          onSecondary: Colors.white,
          surface: ShifaColors.surface,
          onSurface: ShifaColors.textPrimary,
          outline: ShifaColors.border,
          error: ShifaColors.error,
          onError: Colors.white,
          errorContainer: ShifaColors.errorContainer,
          onErrorContainer: ShifaColors.error,
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: ShifaColors.background,
      fontFamily: ShifaTypography.fontFamily,
      fontFamilyFallback: ShifaTypography.fontFamilyFallback,
      textTheme: ShifaTypography.scale,
    );
  }
}

// Backward-compatible names used throughout the existing screens.
const shifaGreen = ShifaColors.primary;
const shifaDeepGreen = ShifaColors.primaryDark;
const shifaInk = ShifaColors.textPrimary;
const shifaMuted = Color(0xFF71817A);
