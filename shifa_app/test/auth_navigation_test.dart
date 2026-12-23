import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/screens/patient/welcome_screen.dart';

import 'support/test_support.dart';

void main() {
  testWidgets('Back on the register page returns to the page it was opened from', (tester) async {
    signedOut();
    FakeServer().on(
      'GET',
      '/auth/providers',
      json: {
        'google': {'enabled': false, 'clientId': null},
        'facebook': {'enabled': false, 'appId': null},
      },
    );
    await pumpScreen(tester, const WelcomeScreen());
    expect(find.text('مرحبًا بك في شفاء'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'تسجيل الدخول'));
    await tester.pumpAndSettle();
    expect(find.text('تسجيل الدخول إلى شفاء'), findsOneWidget);

    // Sign in -> create account -> Back: the sign-in page again, not the start.
    await tester.tap(find.text('أنشئ حسابًا'));
    await tester.pumpAndSettle();
    expect(find.text('أنشئ حسابك في شفاء'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'رجوع'));
    await tester.pumpAndSettle();
    expect(find.text('تسجيل الدخول إلى شفاء'), findsOneWidget);
    expect(find.text('أنشئ حسابك في شفاء'), findsNothing);

    // Create account -> "Sign in" link: goes back to the same sign-in page (no second copy).
    await tester.tap(find.text('أنشئ حسابًا'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'سجّل الدخول'));
    await tester.pumpAndSettle();
    expect(find.text('تسجيل الدخول إلى شفاء'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'رجوع'));
    await tester.pumpAndSettle();
    expect(find.text('مرحبًا بك في شفاء'), findsOneWidget);
  });

  testWidgets('register opened from the start: its link opens sign-in, Back returns to the start', (tester) async {
    signedOut();
    FakeServer().on(
      'GET',
      '/auth/providers',
      json: {
        'google': {'enabled': false, 'clientId': null},
        'facebook': {'enabled': false, 'appId': null},
      },
    );
    await pumpScreen(tester, const WelcomeScreen());
    await tester.tap(find.widgetWithText(OutlinedButton, 'إنشاء حساب'));
    await tester.pumpAndSettle();
    expect(find.text('أنشئ حسابك في شفاء'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'سجّل الدخول'));
    await tester.pumpAndSettle();
    expect(find.text('تسجيل الدخول إلى شفاء'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'رجوع'));
    await tester.pumpAndSettle();
    expect(find.text('مرحبًا بك في شفاء'), findsOneWidget);
  });
}
