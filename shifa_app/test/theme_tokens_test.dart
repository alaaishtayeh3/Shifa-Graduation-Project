import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/l10n/app_locale.dart';
import 'package:shifa_app/theme_tokens.dart';
import 'package:shifa_app/widgets/common_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Shifa design tokens', () {
    test('preserves the existing green identity and legacy aliases', () {
      expect(ShifaColors.primary, const Color(0xFF16845B));
      expect(ShifaColors.primaryDark, const Color(0xFF116B4A));
      expect(ShifaColors.brandAccent, const Color(0xFF218E67));
      expect(ShifaColors.success, const Color(0xFF116B4A));
      expect(ShifaColors.warning, const Color(0xFF9B5727));
      expect(ShifaColors.error, const Color(0xFFB3463A));
      expect(ShifaColors.info, const Color(0xFF2F6F9B));
      expect(shifaGreen, ShifaColors.primary);
      expect(shifaDeepGreen, ShifaColors.primaryDark);
      expect(shifaInk, ShifaColors.textPrimary);
      expect(shifaMuted, ShifaColors.textSecondary);
    });

    test('builds a light theme with semantic Shifa colors and Arabic font fallbacks', () {
      final theme = ShifaTheme.light();

      expect(theme.useMaterial3, isTrue);
      expect(theme.colorScheme.primary, ShifaColors.primary);
      expect(theme.colorScheme.surface, ShifaColors.surface);
      expect(theme.colorScheme.error, ShifaColors.error);
      expect(theme.colorScheme.secondary, ShifaColors.primaryDark);
      expect(theme.colorScheme.tertiary, ShifaColors.info);
      expect(
        contrastRatio(
          theme.colorScheme.secondary,
          theme.colorScheme.onSecondary,
        ),
        greaterThanOrEqualTo(4.5),
      );
      expect(theme.scaffoldBackgroundColor, ShifaColors.background);
      expect(
        theme.textTheme.bodyMedium?.fontFamily,
        ShifaTypography.fontFamily,
      );
      expect(
        theme.textTheme.bodyMedium?.fontFamilyFallback,
        ShifaTypography.fontFamilyFallback,
      );
      expect(theme.inputDecorationTheme.filled, isTrue);
      expect(
        theme.inputDecorationTheme.focusedBorder,
        isA<OutlineInputBorder>(),
      );
      expect(
        theme.filledButtonTheme.style?.minimumSize?.resolve({}),
        const Size(ShifaSizes.touchTarget, ShifaSizes.touchTarget),
      );
      expect(theme.dialogTheme.backgroundColor, ShifaColors.surface);
      expect(theme.snackBarTheme.behavior, SnackBarBehavior.floating);
      const constScale = ShifaTypography.scale;
      expect(constScale.bodyMedium?.fontFamily, ShifaTypography.fontFamily);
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
        expect(ShifaBreakpoints.isCompact(390), isTrue);
        expect(ShifaBreakpoints.isCompact(800), isFalse);
      },
    );
  });

  testWidgets('PageHeading positions its action responsively in RTL and LTR', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
      await AppLocale.instance.setLanguage('ar');
    });
    for (final language in ['ar', 'en']) {
      final locale = AppLocale.instance;
      await locale.setLanguage(language);
      for (final width in [390.0, 1280.0]) {
        await tester.binding.setSurfaceSize(Size(width, 800));
        final title = language == 'ar' ? 'عنوان الصفحة' : 'Page heading';
        final action = language == 'ar' ? 'إجراء' : 'Action';
        await tester.pumpWidget(
          LocaleScope(
            notifier: locale,
            child: MaterialApp(
              locale: locale.locale,
              supportedLocales: const [Locale('ar'), Locale('en')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: ShifaTheme.light(),
              home: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: PageHeading(
                    title: title,
                    subtitle: language == 'ar'
                        ? 'وصف مختصر'
                        : 'Short description',
                    trailing: FilledButton(
                      onPressed: () {},
                      child: Text(action),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final titleFinder = find.text(title);
        final actionFinder = find.widgetWithText(FilledButton, action);
        expect(titleFinder, findsOneWidget);
        expect(actionFinder, findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(
          Directionality.of(tester.element(find.byType(PageHeading))),
          language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );

        final titleRect = tester.getRect(titleFinder);
        final actionRect = tester.getRect(actionFinder);
        if (width < ShifaBreakpoints.compact) {
          expect(actionRect.top, greaterThanOrEqualTo(titleRect.bottom));
          if (language == 'ar') {
            expect(actionRect.right, closeTo(width - 16, 1));
          } else {
            expect(actionRect.left, closeTo(16, 1));
          }
        } else {
          expect(actionRect.top, lessThan(titleRect.bottom));
          expect(actionRect.bottom, greaterThan(titleRect.top));
          if (language == 'ar') {
            expect(titleRect.left, greaterThanOrEqualTo(actionRect.right));
          } else {
            expect(titleRect.right, lessThanOrEqualTo(actionRect.left));
          }
        }
      }
    }
  });
}

double contrastRatio(Color foreground, Color background) {
  double luminance(Color color) {
    double linearize(int channel) {
      final value = channel / 255;
      return value <= 0.04045
          ? value / 12.92
          : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * linearize(color.red) +
        0.7152 * linearize(color.green) +
        0.0722 * linearize(color.blue);
  }

  final l1 = luminance(foreground);
  final l2 = luminance(background);
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}
