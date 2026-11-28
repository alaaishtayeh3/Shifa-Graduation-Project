import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/cart_item.dart';
import 'package:shifa_app/models/json_helpers.dart';
import 'package:shifa_app/models/medicine.dart';
import 'package:shifa_app/screens/patient/cart_review_screen.dart';
import 'package:shifa_app/screens/patient/cart_screen.dart';
import 'package:shifa_app/services/cart_store.dart';

import 'support/test_support.dart';

CartItem _item({
  required String medicineId,
  required String medicineName,
  required int pharmacyId,
  required String pharmacyName,
  required double price,
  int quantity = 1,
}) => CartItem(
  medicine: Medicine(
    id: medicineId,
    name: medicineName,
    genericName: medicineName,
    strength: '10 mg',
    category: 'Test',
    requiresPrescription: false,
  ),
  pharmacyId: pharmacyId,
  pharmacyName: pharmacyName,
  pharmacyArea: 'Central',
  unitPrice: price,
  quantity: quantity,
);

Map<String, dynamic> _addressJson({
  required int id,
  required String street,
  required String area,
  bool isDefault = false,
}) => {
  'id': id,
  'label': 'home',
  'city': 'City',
  'area': area,
  'neighborhood': 'Neighborhood',
  'street': street,
  'isDefault': isDefault,
};

Map<String, dynamic> _pharmacyJson({
  required int id,
  required String name,
  required List<Map<String, dynamic>> zones,
  bool deliveryAvailable = true,
}) => {
  'id': id,
  'name': name,
  'area': 'Central',
  'deliveryAvailable': deliveryAvailable,
  'deliveryZones': zones,
};

void main() {
  testWidgets('shows all pharmacy groups and accurate subtotals and total', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on('GET', '/profile/addresses', json: [])
      ..on(
        'GET',
        '/pharmacies/51',
        json: _pharmacyJson(id: 51, name: 'First pharmacy', zones: []),
      )
      ..on(
        'GET',
        '/pharmacies/52',
        json: _pharmacyJson(id: 52, name: 'Second pharmacy', zones: []),
      );
    final cart = CartStore.preview([
      _item(
        medicineId: '1',
        medicineName: 'First medicine',
        pharmacyId: 51,
        pharmacyName: 'First pharmacy',
        price: 4,
        quantity: 2,
      ),
      _item(
        medicineId: '2',
        medicineName: 'Second medicine',
        pharmacyId: 51,
        pharmacyName: 'First pharmacy',
        price: 3,
      ),
      _item(
        medicineId: '3',
        medicineName: 'Third medicine',
        pharmacyId: 52,
        pharmacyName: 'Second pharmacy',
        price: 10,
      ),
    ]);

    await pumpScreen(tester, CartReviewScreen(cart: cart), language: 'en');

    expect(find.text('Participating pharmacies: 2'), findsOneWidget);
    expect(find.text('First pharmacy'), findsOneWidget);
    expect(find.text('Second pharmacy'), findsOneWidget);
    expect(find.text('First medicine · 2 × 4.00'), findsOneWidget);
    expect(find.text('Second medicine · 1 × 3.00'), findsOneWidget);
    expect(find.text('Third medicine · 1 × 10.00'), findsOneWidget);
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('pharmacy-subtotal-51-First pharmacy')),
          )
          .data,
      shekel(11),
    );
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('pharmacy-subtotal-52-Second pharmacy')),
          )
          .data,
      shekel(10),
    );
    expect(find.byKey(const ValueKey('draft-overall-total')), findsOneWidget);
    expect(find.text(shekel(21)), findsOneWidget);
    expect(find.byKey(const ValueKey('draft-only-notice')), findsOneWidget);
    expect(server.calls('POST', '/orders'), isEmpty);
    expect(cart.items, hasLength(3));
  });

  testWidgets('fulfillment is global and saved address updates coverage', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on(
        'GET',
        '/profile/addresses',
        json: [
          _addressJson(
            id: 1,
            street: 'First street',
            area: 'Area One',
            isDefault: true,
          ),
          _addressJson(id: 2, street: 'Second street', area: 'Area Two'),
        ],
      )
      ..on(
        'GET',
        '/pharmacies/61',
        json: _pharmacyJson(
          id: 61,
          name: 'North pharmacy',
          zones: const [
            {'area': 'Area One', 'fee': 4.0},
          ],
        ),
      )
      ..on(
        'GET',
        '/pharmacies/62',
        json: _pharmacyJson(
          id: 62,
          name: 'South pharmacy',
          zones: const [
            {'area': 'Area Two', 'fee': 6.0},
          ],
        ),
      );
    final cart = CartStore.preview([
      _item(
        medicineId: '11',
        medicineName: 'Medicine A',
        pharmacyId: 61,
        pharmacyName: 'North pharmacy',
        price: 5,
      ),
      _item(
        medicineId: '12',
        medicineName: 'Medicine B',
        pharmacyId: 62,
        pharmacyName: 'South pharmacy',
        price: 7,
      ),
    ]);

    await pumpScreen(tester, CartReviewScreen(cart: cart), language: 'en');
    final fulfillmentFinder = find.byKey(const ValueKey('draft-fulfillment'));
    expect(tester.widget<SegmentedButton<String>>(fulfillmentFinder).selected, {
      'pickup',
    });
    expect(server.calls('GET', '/profile/addresses'), hasLength(1));
    expect(find.byKey(const ValueKey('draft-address-selector')), findsNothing);

    await tester.tap(find.text('One delivery'));
    await tester.pumpAndSettle();
    expect(tester.widget<SegmentedButton<String>>(fulfillmentFinder).selected, {
      'delivery',
    });
    expect(
      find.byKey(const ValueKey('draft-address-selector')),
      findsOneWidget,
    );
    expect(find.text('North pharmacy: Coverage available'), findsOneWidget);
    expect(
      find.text('South pharmacy: Address outside delivery zones'),
      findsOneWidget,
    );
    expect(find.textContaining('Pharmacy fee: ${shekel(4)}'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('combined-fee-unavailable')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('draft-address-selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Second street').last);
    await tester.pumpAndSettle();
    expect(
      find.text('North pharmacy: Address outside delivery zones'),
      findsOneWidget,
    );
    expect(find.text('South pharmacy: Coverage available'), findsOneWidget);
    expect(find.textContaining('Pharmacy fee: ${shekel(6)}'), findsOneWidget);
    expect(server.calls('POST', '/orders'), isEmpty);
    expect(cart.items, hasLength(2));
  });

  testWidgets('unknown and unavailable pharmacy delivery is not overstated', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on(
        'GET',
        '/profile/addresses',
        json: [
          _addressJson(id: 9, street: 'Main', area: 'Area X', isDefault: true),
        ],
      )
      ..on(
        'GET',
        '/pharmacies/71',
        json: _pharmacyJson(
          id: 71,
          name: 'No delivery pharmacy',
          zones: const [],
          deliveryAvailable: false,
        ),
      );
    server.on(
      'GET',
      '/pharmacies/72',
      json: _pharmacyJson(
        id: 72,
        name: 'Unknown coverage pharmacy',
        zones: const [],
      ),
    );
    final cart = CartStore.preview([
      _item(
        medicineId: '21',
        medicineName: 'Medicine C',
        pharmacyId: 71,
        pharmacyName: 'No delivery pharmacy',
        price: 8,
      ),
      _item(
        medicineId: '23',
        medicineName: 'No zone data medicine',
        pharmacyId: 72,
        pharmacyName: 'Unknown coverage pharmacy',
        price: 6,
      ),
      CartItem(
        medicine: const Medicine(
          id: '22',
          name: 'Preview medicine',
          genericName: 'Preview',
          strength: '5 mg',
          category: 'Test',
          requiresPrescription: false,
        ),
        pharmacyName: 'Preview pharmacy',
        pharmacyArea: 'Area X',
        unitPrice: 2,
        quantity: 1,
      ),
    ]);

    await pumpScreen(tester, CartReviewScreen(cart: cart), language: 'en');
    await tester.tap(find.text('One delivery'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining(
        'No delivery pharmacy: Pharmacy delivery unavailable',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('Preview pharmacy: Coverage could not be verified'),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        'Unknown coverage pharmacy: Coverage could not be verified',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('Unknown coverage pharmacy: Address outside'),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('combined-fee-unavailable')),
      findsOneWidget,
    );
    expect(find.textContaining('Pharmacy fee:'), findsNothing);
    expect(server.calls('POST', '/orders'), isEmpty);
    expect(cart.items, hasLength(3));
  });

  testWidgets('preview delivery explains that saved addresses are not loaded', (
    tester,
  ) async {
    final server = FakeServer();
    final cart = CartStore.preview([
      _item(
        medicineId: '24',
        medicineName: 'Preview-only medicine',
        pharmacyId: 73,
        pharmacyName: 'Preview-only pharmacy',
        price: 2,
      ),
    ]);

    await pumpScreen(
      tester,
      CartReviewScreen(cart: cart, previewOnly: true),
      language: 'en',
    );
    await tester.tap(find.text('One delivery'));
    await tester.pumpAndSettle();

    expect(
      find.text('Saved addresses are not loaded in preview mode.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('draft-no-addresses')), findsNothing);
    expect(server.calls('GET', '/profile/addresses'), isEmpty);
    expect(server.calls('GET', '/pharmacies/73'), isEmpty);
    expect(server.calls('POST', '/orders'), isEmpty);
  });

  testWidgets('empty cart has an empty state and no order side effects', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer();
    final cart = CartStore.preview([]);

    await pumpScreen(tester, CartReviewScreen(cart: cart), language: 'en');

    expect(find.text('Your cart is empty'), findsOneWidget);
    expect(find.byKey(const ValueKey('draft-fulfillment')), findsNothing);
    expect(server.calls('POST', '/orders'), isEmpty);
    expect(cart.items, isEmpty);
  });

  testWidgets('saved address errors can be retried from the delivery draft', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on(
        'GET',
        '/profile/addresses',
        status: 503,
        json: {'error': 'temporarily unavailable'},
      );
    final cart = CartStore.preview([
      _item(
        medicineId: '41',
        medicineName: 'Retry medicine',
        pharmacyId: 91,
        pharmacyName: 'Retry pharmacy',
        price: 3,
      ),
    ]);
    server.on(
      'GET',
      '/pharmacies/91',
      json: _pharmacyJson(id: 91, name: 'Retry pharmacy', zones: []),
    );

    await pumpScreen(tester, CartReviewScreen(cart: cart), language: 'en');
    await tester.tap(find.text('One delivery'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load saved addresses.'), findsOneWidget);
    expect(find.byKey(const ValueKey('retry-draft-addresses')), findsOneWidget);

    server.on('GET', '/profile/addresses', json: []);
    await tester.tap(find.byKey(const ValueKey('retry-draft-addresses')));
    await tester.pumpAndSettle();
    expect(find.textContaining('No saved addresses.'), findsOneWidget);
    expect(server.calls('GET', '/profile/addresses'), hasLength(2));
  });

  testWidgets('review remains responsive in Arabic and English', (
    tester,
  ) async {
    const sizes = [Size(390, 844), Size(800, 1024), Size(1280, 900)];
    for (final language in ['en', 'ar']) {
      for (final size in sizes) {
        final cart = CartStore.preview([
          _item(
            medicineId: '51',
            medicineName: 'Responsive medicine',
            pharmacyId: 101,
            pharmacyName: 'Responsive pharmacy',
            price: 5,
          ),
        ]);
        await pumpScreen(
          tester,
          CartReviewScreen(cart: cart, previewOnly: true),
          size: size,
          language: language,
        );
        expect(find.text('Responsive medicine · 1 × 5.00'), findsOneWidget);
        expect(
          Directionality.of(
            tester.element(find.byKey(const ValueKey('draft-fulfillment'))),
          ),
          language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey('draft-fulfillment')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey('draft-fulfillment')),
            matching: find.byIcon(Icons.delivery_dining_outlined),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets(
    'authenticated delivery address and coverage remain usable at narrow widths',
    (tester) async {
      const size = Size(320, 780);
      for (final language in ['en', 'ar']) {
        await signInAs('patient');
        final longStreet = language == 'ar'
            ? 'شارع طويل لاختبار عرض العنوان وتفاصيل المبنى في شاشة الهاتف الضيقة'
            : 'Long street name used to verify address detail wrapping on a narrow phone';
        final longPharmacy = language == 'ar'
            ? 'صيدلية الاختبار ذات الاسم الطويل جدًا'
            : 'A pharmacy with a deliberately long display name';
        final server = FakeServer()
          ..on(
            'GET',
            '/profile/addresses',
            json: [
              _addressJson(
                id: 201,
                street: longStreet,
                area: 'Area One',
                isDefault: true,
              ),
              _addressJson(
                id: 202,
                street: 'Second selectable street',
                area: 'Area Two',
              ),
            ],
          )
          ..on(
            'GET',
            '/pharmacies/201',
            json: _pharmacyJson(id: 201, name: longPharmacy, zones: const []),
          );
        final cart = CartStore.preview([
          _item(
            medicineId: '201',
            medicineName: 'Responsive delivery medicine',
            pharmacyId: 201,
            pharmacyName: longPharmacy,
            price: 9,
          ),
        ]);

        await pumpScreen(
          tester,
          CartReviewScreen(key: ValueKey(language), cart: cart),
          size: size,
          language: language,
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey('draft-fulfillment')),
        );
        await tester.tap(find.text(language == 'en' ? 'Delivery' : 'توصيل'));
        await tester.pumpAndSettle();

        final addressDetails = find.byKey(
          const ValueKey('draft-selected-address-details'),
        );
        expect(addressDetails, findsOneWidget);
        expect(tester.widget<Text>(addressDetails).data, contains(longStreet));
        final detailsRect = tester.getRect(addressDetails);
        expect(detailsRect.left, greaterThanOrEqualTo(0));
        expect(detailsRect.right, lessThanOrEqualTo(size.width));

        final coverageText = language == 'en'
            ? '$longPharmacy: Coverage could not be verified'
            : '$longPharmacy: تعذر التحقق من التغطية';
        final coverage = find.text(coverageText);
        expect(coverage, findsOneWidget);
        final coverageRect = tester.getRect(coverage);
        expect(coverageRect.left, greaterThanOrEqualTo(0));
        expect(coverageRect.right, lessThanOrEqualTo(size.width));
        expect(tester.takeException(), isNull);

        final selector = find.byKey(const ValueKey('draft-address-selector'));
        await tester.ensureVisible(selector);
        await tester.tap(selector);
        await tester.pumpAndSettle();
        expect(find.textContaining('Second selectable street'), findsOneWidget);
        await tester.tap(find.textContaining('Second selectable street'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(addressDetails).data,
          contains('Second selectable street'),
        );
        expect(tester.takeException(), isNull);
        expect(server.calls('GET', '/profile/addresses'), hasLength(1));
        expect(server.calls('POST', '/orders'), isEmpty);
      }
    },
  );

  testWidgets('review navigation returns to cart without clearing contents', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on('GET', '/profile/addresses', json: [])
      ..on(
        'GET',
        '/pharmacies/81',
        json: _pharmacyJson(id: 81, name: 'Return pharmacy', zones: []),
      );
    final cart = CartStore.preview([
      _item(
        medicineId: '31',
        medicineName: 'Return medicine',
        pharmacyId: 81,
        pharmacyName: 'Return pharmacy',
        price: 5,
      ),
    ]);

    await pumpScreen(tester, CartScreen(previewStore: cart), language: 'en');
    await tester.tap(find.byKey(const ValueKey('review-entire-cart')));
    await tester.pumpAndSettle();
    expect(find.byType(CartReviewScreen), findsOneWidget);
    expect(
      find.text(
        'Draft review only. No order or delivery has been submitted or booked.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('return-to-cart')));
    await tester.pumpAndSettle();
    expect(find.byType(CartScreen), findsOneWidget);
    expect(find.text('Return medicine'), findsOneWidget);
    expect(cart.items, hasLength(1));
    expect(server.calls('POST', '/orders'), isEmpty);
  });
}
