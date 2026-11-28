import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:shifa_app/main.dart';

import 'support/test_support.dart';

void main() {
  testWidgets(
    'the app starts on the welcome page and a guest continues to the home page',
    (tester) async {
      signedOut();
      FakeServer()
        ..on(
          'GET',
          '/medicines',
          json: [
            {
              'id': 1,
              'name': 'باراسيتامول',
              'genericName': 'Paracetamol',
              'strength': '500 ملغ',
              'category': 'مسكنات',
              'requiresPrescription': false,
              'offerCount': 3,
            },
          ],
        )
        ..on('GET', '/pharmacies', json: [pharmacyJson()]);
      tester.view.physicalSize = const Size(1100, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      // First comes the welcome page with one unified sign-in action.
      expect(find.byType(FilledButton), findsOneWidget);
      expect(find.text('إنشاء حساب'), findsOneWidget);
      await tester.tap(find.text('المتابعة كزائر'));
      await tester.pumpAndSettle();

      // The home page shows real data from the server: a medicine and a pharmacy.
      expect(find.textContaining('اعثر على دوائك'), findsOneWidget);
      expect(find.text('باراسيتامول'), findsOneWidget);
      expect(find.text('3 عروض'), findsOneWidget);
      expect(find.text('صيدلية الأمل'), findsOneWidget);
    },
  );
}
