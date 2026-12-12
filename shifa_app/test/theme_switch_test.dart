import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shifa_app/services/app_theme.dart';
import 'package:shifa_app/theme_tokens.dart';
import 'package:shifa_app/widgets/common_widgets.dart';

import 'support/test_support.dart';

void main() {
  tearDown(() => ShifaColors.isDark = false);

  testWidgets('the switch repaints a card and remembers the choice', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const Scaffold(
        body: Column(
          // A const card does not rebuild unless it is asked to.
          children: [
            ThemeToggle(),
            SectionCard(child: Text('card')),
          ],
        ),
      ),
      language: 'en',
    );
    Color? cardColor() => tester
        .widget<Material>(
          find
              .ancestor(of: find.text('card'), matching: find.byType(Material))
              .first,
        )
        .color;
    final light = cardColor();

    await tester.tap(find.byTooltip('Dark mode'));
    await tester.pumpAndSettle();

    expect(AppTheme.instance.isDark, isTrue);
    expect(cardColor(), isNot(light));
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('shifa.theme.dark'), isTrue);

    await tester.tap(find.byTooltip('Light mode'));
    await tester.pumpAndSettle();
    expect(cardColor(), light);
  });

  test('both themes keep text readable on their surfaces', () {
    double contrast(Color a, Color b) {
      final first = a.computeLuminance();
      final second = b.computeLuminance();
      final high = first > second ? first : second;
      final low = first > second ? second : first;
      return (high + 0.05) / (low + 0.05);
    }

    for (final dark in [false, true]) {
      ShifaColors.isDark = dark;
      for (final surface in [ShifaColors.surface, ShifaColors.background]) {
        for (final ink in [
          ShifaColors.textPrimary,
          ShifaColors.textSecondary,
          ShifaColors.primaryDark,
          ShifaColors.error,
          ShifaColors.warning,
          ShifaColors.info,
        ]) {
          expect(contrast(ink, surface), greaterThanOrEqualTo(4.5));
        }
      }
      final scheme = ShifaTheme.current().colorScheme;
      expect(
        contrast(scheme.onPrimary, scheme.primary),
        greaterThanOrEqualTo(4.5),
      );
    }
  });
}
