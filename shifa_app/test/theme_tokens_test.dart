import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/theme_tokens.dart';

void main() {
  group('Shifa design tokens', () {
    test('preserves the existing green identity and legacy aliases', () {
      expect(ShifaColors.primary, const Color(0xFF16845B));
      expect(ShifaColors.primaryDark, const Color(0xFF116B4A));
      expect(shifaGreen, ShifaColors.primary);
      expect(shifaDeepGreen, ShifaColors.primaryDark);
      expect(shifaInk, ShifaColors.textPrimary);
      expect(shifaMuted, const Color(0xFF71817A));
    });

    test('builds a light theme with semantic Shifa colors and Arabic font fallbacks', () {
      final theme = ShifaTheme.light();

      expect(theme.useMaterial3, isTrue);
      expect(theme.colorScheme.primary, ShifaColors.primary);
      expect(theme.colorScheme.surface, ShifaColors.surface);
      expect(theme.colorScheme.error, ShifaColors.error);
      expect(theme.scaffoldBackgroundColor, ShifaColors.background);
      expect(
        theme.textTheme.bodyMedium?.fontFamily,
        ShifaTypography.fontFamily,
      );
      expect(
        theme.textTheme.bodyMedium?.fontFamilyFallback,
        ShifaTypography.fontFamilyFallback,
      );
    });

    test(
      'defines a complete shared type, spacing, radius, and breakpoint scale',
      () {
        expect(ShifaTypography.scale.headlineMedium?.fontSize, 28);
        expect(ShifaTypography.scale.bodyMedium?.fontSize, 14);
        expect(ShifaTypography.scale.labelLarge?.fontSize, 14);
        expect(ShifaSpacing.xs, lessThan(ShifaSpacing.md));
        expect(ShifaSpacing.md, lessThan(ShifaSpacing.xl));
        expect(ShifaRadii.control, lessThan(ShifaRadii.card));
        expect(ShifaBreakpoints.compact, lessThan(ShifaBreakpoints.navigation));
        expect(ShifaBreakpoints.navigation, lessThan(ShifaBreakpoints.wide));
        expect(
          ShifaBreakpoints.contentMaxWidth,
          greaterThan(ShifaBreakpoints.wide),
        );
      },
    );
  });
}
