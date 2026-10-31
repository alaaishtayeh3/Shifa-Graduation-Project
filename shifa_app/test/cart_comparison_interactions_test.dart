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
}
