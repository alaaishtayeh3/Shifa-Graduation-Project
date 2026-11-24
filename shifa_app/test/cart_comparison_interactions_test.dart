import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/cart_item.dart';
import 'package:shifa_app/models/medicine.dart';
import 'package:shifa_app/screens/patient/cart_comparison_screen.dart';

import 'support/test_support.dart';

CartItem _item(String id, String name) => CartItem(
  medicine: Medicine(
    id: id,
    name: name,
    genericName: 'Ingredient',
    strength: '10 mg',
    category: 'Medicine',
    requiresPrescription: false,
  ),
  unitPrice: 5,
  pharmacyName: 'Current pharmacy',
  pharmacyArea: 'Ramallah',
  quantity: 1,
  pharmacyId: 1,
);

void main() {
  testWidgets(
    'cart comparison is translated and can retry partial offer failures',
    (tester) async {
      final server = FakeServer()
        ..on('GET', '/medicines/5/offers', json: [])
        ..on(
          'GET',
          '/medicines/6/offers',
          status: 503,
          json: {'error': 'Unavailable'},
        );

      await pumpScreen(
        tester,
        CartComparisonScreen(
          items: [_item('5', 'First medicine'), _item('6', 'Second medicine')],
        ),
        language: 'en',
      );

      expect(find.text('Compare list prices'), findsWidgets);
      expect(
        find.textContaining('Could not load offers for one or more medicines.'),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);

      server.on(
        'GET',
        '/medicines/6/offers',
        json: [
          {
            'pharmacyId': 9,
            'pharmacyName': 'Retry Pharmacy',
            'area': 'Nablus',
            'price': 7.5,
            'currency': 'ILS',
            'available': true,
            'stockQuantity': 8,
          },
        ],
      );
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Retry Pharmacy'), findsOneWidget);
      expect(
        find.text('There are no reference offers for this medicine.'),
        findsOneWidget,
      );
      expect(server.calls('GET', '/medicines/6/offers'), hasLength(2));
    },
  );

  testWidgets('offer comparison stays readable across widths and directions', (
    tester,
  ) async {
    const sizes = [Size(390, 844), Size(800, 1024), Size(1280, 900)];
    for (final language in ['en', 'ar']) {
      for (final size in sizes) {
        FakeServer().on(
          'GET',
          '/medicines/5/offers',
          json: [
            {
              'pharmacyId': 9,
              'pharmacyName': 'Hope Pharmacy',
              'area': 'Ramallah',
              'price': 7.5,
              'currency': 'ILS',
              'available': true,
              'stockQuantity': 8,
            },
          ],
        );
        await pumpScreen(
          tester,
          CartComparisonScreen(items: [_item('5', 'Test medicine')]),
          size: size,
          language: language,
        );

        expect(find.text('Hope Pharmacy'), findsOneWidget);
        expect(find.textContaining('7.50'), findsOneWidget);
        if (language == 'en') {
          expect(find.textContaining('Reported stock: 8'), findsOneWidget);
        }
        expect(
          Directionality.of(tester.element(find.text('Hope Pharmacy'))),
          language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        expect(tester.takeException(), isNull);
      }
    }
  });
}
