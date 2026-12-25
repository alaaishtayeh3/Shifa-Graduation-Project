import 'package:flutter/material.dart';

/// The colours that differ between the light and the dark theme.
class _Palette {
  const _Palette({
    required this.primaryDark,
    required this.onPrimaryContainer,
    required this.primaryContainer,
    required this.textPrimary,
    required this.textSecondary,
    required this.background,
    required this.surface,
    required this.border,
    required this.borderSubtle,
    required this.selectedSurface,
    required this.success,
    required this.successContainer,
    required this.info,
    required this.infoContainer,
    required this.warning,
    required this.warningContainer,
    required this.error,
    required this.errorContainer,
  });

  final Color primaryDark;
  final Color onPrimaryContainer;
  final Color primaryContainer;
  final Color textPrimary;
  final Color textSecondary;
  final Color background;
  final Color surface;
  final Color border;
  final Color borderSubtle;
  final Color selectedSurface;
  final Color success;
  final Color successContainer;
  final Color info;
  final Color infoContainer;
  final Color warning;
  final Color warningContainer;
  final Color error;
  final Color errorContainer;
}

const _light = _Palette(
  primaryDark: Color(0xFF116B4A),
  onPrimaryContainer: Color(0xFF116B4A),
  primaryContainer: Color(0xFFEAF6F0),
  textPrimary: Color(0xFF18352A),
  textSecondary: Color(0xFF64756D),
  background: Color(0xFFF8FBF9),
  surface: Color(0xFFFFFFFF),
  border: Color(0xFFE6EFEA),
  borderSubtle: Color(0xFFE8EFEB),
  selectedSurface: Color(0xFFEAF6F0),
  success: Color(0xFF116B4A),
  successContainer: Color(0xFFEAF6F0),
  info: Color(0xFF2F6F9B),
  infoContainer: Color(0xFFE8F2FB),
  warning: Color(0xFF9B5727),
  warningContainer: Color(0xFFFFF5E8),
  error: Color(0xFFB3463A),
  errorContainer: Color(0xFFFDECEA),
);

const _dark = _Palette(
  primaryDark: Color(0xFF6FD6A8),
  onPrimaryContainer: Color(0xFF8FE0BC),
  primaryContainer: Color(0xFF17372B),
  textPrimary: Color(0xFFE5F0EA),
  textSecondary: Color(0xFF9EB2A8),
  background: Color(0xFF0F1613),
  surface: Color(0xFF18211D),
  border: Color(0xFF2C3B34),
  borderSubtle: Color(0xFF26332D),
  selectedSurface: Color(0xFF1D3B2F),
  success: Color(0xFF6FD6A8),
  successContainer: Color(0xFF17372B),
  info: Color(0xFF85BEE8),
  infoContainer: Color(0xFF162C3D),
  warning: Color(0xFFE5A672),
  warningContainer: Color(0xFF3B2A18),
  error: Color(0xFFF2958A),
  errorContainer: Color(0xFF412220),
);

/// Semantic colors for Shifa's patient and staff interfaces.
///
/// The surfaces and inks follow [isDark], so they cannot be used inside a
/// `const` expression. The brand colours are the same in both themes.
abstract final class ShifaColors {
  /// Change it through AppTheme, which also repaints the screens.
  static bool isDark = false;

  static _Palette get _now => isDark ? _dark : _light;

  // The same in both themes. [brand] and [brandDeep] are backgrounds that
  // carry white text.
  static const brandAccent = Color(0xFF218E67);
  static const brandDeep = Color(0xFF116B4A);
  static const primary = Color(0xFF16845B);
  static const onPrimary = Colors.white;
  static const rating = Color(0xFFE0A526);

  static Color get primaryDark => _now.primaryDark;
  static Color get onPrimaryContainer => _now.onPrimaryContainer;
  static Color get primaryContainer => _now.primaryContainer;
  static Color get textPrimary => _now.textPrimary;
  static Color get textSecondary => _now.textSecondary;
  static Color get background => _now.background;
  static Color get surface => _now.surface;
  static Color get border => _now.border;
  static Color get borderSubtle => _now.borderSubtle;
  static Color get selectedSurface => _now.selectedSurface;
  static Color get success => _now.success;
  static Color get successContainer => _now.successContainer;
  static Color get info => _now.info;
  static Color get infoContainer => _now.infoContainer;
  static Color get warning => _now.warning;
  static Color get warningContainer => _now.warningContainer;
  static Color get error => _now.error;
  static Color get errorContainer => _now.errorContainer;
}

/// Soft shadows that lift cards off the page. They are barely there in the
/// dark theme, where borders already do the work.
abstract final class ShifaShadows {
  static List<BoxShadow> get card => ShifaColors.isDark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x0D16352A),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
          BoxShadow(
            color: Color(0x0A16352A),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ];

  /// For panels that float above the rest, such as menus and sheets.
  static List<BoxShadow> get raised => ShifaColors.isDark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x1A16352A),
            blurRadius: 32,
            offset: Offset(0, 14),
          ),
        ];
}

/// Typography shared across Arabic and English screens.
///
/// Cairo provides a refined Arabic look while staying clear at interface sizes.
/// The bundled variable font also supports consistent rendering on Flutter Web.
abstract final class ShifaTypography {
  static const fontFamily = 'Cairo';
  static const fontFamilyFallback = <String>[
    'ShifaSymbols',
    'Noto Sans Arabic',
    'Noto Naskh Arabic',
    'Noto Sans',
    'sans-serif',
  ];

  /// Material 3 size hierarchy with explicit Shifa weights and readable line
  /// heights for Arabic shaping and mixed Arabic/Latin content.
  static const scale = TextTheme(
    displayLarge: TextStyle(
      fontFamily: fontFamily,
      fontSize: 57,
      fontWeight: FontWeight.w400,
    ),
    displayMedium: TextStyle(
      fontFamily: fontFamily,
      fontSize: 45,
      fontWeight: FontWeight.w400,
    ),
    displaySmall: TextStyle(
      fontFamily: fontFamily,
      fontSize: 36,
      fontWeight: FontWeight.w400,
    ),
    headlineLarge: TextStyle(
      fontFamily: fontFamily,
      fontSize: 32,
      fontWeight: FontWeight.w700,
    ),
    headlineMedium: TextStyle(
      fontFamily: fontFamily,
      fontSize: 28,
      fontWeight: FontWeight.w700,
    ),
    headlineSmall: TextStyle(
      fontFamily: fontFamily,
      fontSize: 24,
      fontWeight: FontWeight.w700,
    ),
    titleLarge: TextStyle(
      fontFamily: fontFamily,
      fontSize: 22,
      fontWeight: FontWeight.w700,
    ),
    titleMedium: TextStyle(
      fontFamily: fontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w600,
    ),
    titleSmall: TextStyle(
      fontFamily: fontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
    bodyLarge: TextStyle(
      fontFamily: fontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w400,
    ),
    bodyMedium: TextStyle(
      fontFamily: fontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w400,
    ),
    bodySmall: TextStyle(
      fontFamily: fontFamily,
      fontSize: 12,
      fontWeight: FontWeight.w400,
    ),
    labelLarge: TextStyle(
      fontFamily: fontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
    labelMedium: TextStyle(
      fontFamily: fontFamily,
      fontSize: 12,
      fontWeight: FontWeight.w600,
    ),
    labelSmall: TextStyle(
      fontFamily: fontFamily,
      fontSize: 11,
      fontWeight: FontWeight.w600,
    ),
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

/// Common control dimensions, in logical pixels.
abstract final class ShifaSizes {
  static const touchTarget = 48.0;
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

  /// Shared predicate for layouts that need to stack headings and actions.
  static bool isCompact(double width) => width < compact;
}

/// Builds the shared themes without changing navigation or screen layout.
abstract final class ShifaTheme {
  static ThemeData light() => _build(_light, Brightness.light);

  static ThemeData dark() => _build(_dark, Brightness.dark);

  /// The theme matching [ShifaColors.isDark].
  static ThemeData current() => ShifaColors.isDark ? dark() : light();

  static ThemeData _build(_Palette p, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: ShifaColors.primary,
          brightness: brightness,
        ).copyWith(
          // Dark surfaces need a light accent with dark text on it.
          primary: isDark ? p.primaryDark : ShifaColors.primary,
          onPrimary: isDark ? const Color(0xFF06281A) : ShifaColors.onPrimary,
          surfaceContainerLowest: isDark ? p.background : null,
          surfaceContainerLow: isDark ? p.surface : null,
          surfaceContainer: isDark ? p.surface : null,
          surfaceContainerHigh: isDark ? p.selectedSurface : null,
          surfaceContainerHighest: isDark ? p.border : null,
          onSurfaceVariant: isDark ? p.textSecondary : null,
          primaryContainer: p.primaryContainer,
          onPrimaryContainer: p.onPrimaryContainer,
          secondary: p.primaryDark,
          onSecondary: isDark ? const Color(0xFF06281A) : Colors.white,
          secondaryContainer: p.primaryContainer,
          onSecondaryContainer: p.primaryDark,
          tertiary: p.info,
          onTertiary: isDark ? const Color(0xFF06212F) : Colors.white,
          tertiaryContainer: p.infoContainer,
          onTertiaryContainer: p.info,
          surface: p.surface,
          onSurface: p.textPrimary,
          outline: p.border,
          error: p.error,
          onError: isDark ? const Color(0xFF3A100B) : Colors.white,
          errorContainer: p.errorContainer,
          onErrorContainer: p.error,
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.background,
      fontFamily: ShifaTypography.fontFamily,
      fontFamilyFallback: ShifaTypography.fontFamilyFallback,
      textTheme: ShifaTypography.scale,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: ShifaSpacing.md,
          vertical: ShifaSpacing.sm,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ShifaRadii.control),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ShifaRadii.control),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ShifaRadii.control),
          borderSide: const BorderSide(color: ShifaColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ShifaRadii.control),
          borderSide: BorderSide(color: p.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ShifaRadii.control),
          borderSide: BorderSide(color: p.error, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(
            ShifaSizes.touchTarget,
            ShifaSizes.touchTarget,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ShifaRadii.control),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(
            ShifaSizes.touchTarget,
            ShifaSizes.touchTarget,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ShifaRadii.control),
          ),
          side: BorderSide(color: p.border),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(
            ShifaSizes.touchTarget,
            ShifaSizes.touchTarget,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ShifaRadii.control),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ShifaRadii.panel),
        ),
        titleTextStyle: ShifaTypography.scale.titleLarge?.copyWith(
          color: p.textPrimary,
        ),
        contentTextStyle: ShifaTypography.scale.bodyMedium?.copyWith(
          color: p.textSecondary,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ShifaColors.brandDeep,
        contentTextStyle: ShifaTypography.scale.bodyMedium?.copyWith(
          color: Colors.white,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ShifaRadii.control),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      dividerTheme: DividerThemeData(color: p.border, space: 1, thickness: 1),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: p.border),
        backgroundColor: p.surface,
        selectedColor: p.primaryContainer,
        checkmarkColor: p.primaryDark,
        labelStyle: ShifaTypography.scale.labelLarge?.copyWith(
          color: p.textPrimary,
        ),
        padding: const EdgeInsets.symmetric(horizontal: ShifaSpacing.xxs),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: ShifaColors.brandDeep,
          borderRadius: BorderRadius.circular(ShifaRadii.small),
        ),
        textStyle: ShifaTypography.scale.bodySmall?.copyWith(
          color: Colors.white,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: ShifaColors.primary,
      ),
    );
  }
}

// Backward-compatible names used throughout the existing screens.
const shifaGreen = ShifaColors.primary;
Color get shifaDeepGreen => ShifaColors.primaryDark;
Color get shifaInk => ShifaColors.textPrimary;
Color get shifaMuted => ShifaColors.textSecondary;
