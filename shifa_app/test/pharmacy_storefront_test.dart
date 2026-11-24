import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/medicine.dart';
import 'package:shifa_app/screens/patient/pharmacy_detail_screen.dart';
import 'package:shifa_app/services/cart_store.dart';

import 'support/test_support.dart';

Map<String, dynamic> _row(
  int id,
  String name,
  String generic,
  double price, {
  bool available = true,
  bool rx = false,
}) => {
  'id': id,
  'name': name,
  'genericName': generic,
  'strength': '500 ملغ',
  'category': 'مسكنات',
  'requiresPrescription': rx,
  'price': price,
  'available': available,
};

FakeServer _server({List<Map<String, dynamic>>? medicines}) => FakeServer()
  ..on('GET', '/pharmacies/1', json: pharmacyJson())
  ..on(
    'GET',
    '/pharmacies/1/medicines',
    json:
        medicines ??
        [
          _row(1, 'باراسيتامول', 'Paracetamol', 12.5),
          _row(2, 'أموكسيسيلين', 'Amoxicillin', 30, rx: true),
          _row(3, 'فيتامين C', 'Vitamin C', 8, available: false),
        ],
  )
  ..on(
    'GET',
    '/pharmacies/1/ratings',
    json: {'average': null, 'count': 0, 'breakdown': {}, 'ratings': []},
  );

void main() {
  setUp(() {
    final cart = CartStore.instance;
    for (final item in cart.items) {
      cart.remove(item);
    }
  });

  testWidgets("opens on the pharmacy's own shelf with its banner and prices", (
    tester,
  ) async {
    _server();
    await pumpScreen(tester, const PharmacyDetailScreen(pharmacyId: 1));

    // banner
    expect(find.text('صيدلية الأمل'), findsOneWidget);
    expect(find.text('مفتوحة الآن'), findsOneWidget);
    expect(find.text('توصيل متاح'), findsOneWidget);
    // shelf
    expect(find.text('باراسيتامول'), findsOneWidget);
    expect(find.text('12.50 ₪'), findsOneWidget);
    expect(find.text('أموكسيسيلين'), findsOneWidget);
    expect(find.text('يحتاج وصفة طبية'), findsOneWidget);
    expect(find.text('غير متوفر'), findsOneWidget); // the unavailable vitamin
    expect(find.widgetWithText(FilledButton, 'أضف للسلة'), findsNWidgets(2));
  });

  testWidgets('searching filters the shelf by brand or generic name', (
    tester,
  ) async {
    _server();
    await pumpScreen(tester, const PharmacyDetailScreen(pharmacyId: 1));

    await tester.enterText(find.byType(TextField), 'amox');
    await tester.pumpAndSettle();
    expect(find.text('أموكسيسيلين'), findsOneWidget);
    expect(find.text('باراسيتامول'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('لا توجد أدوية مطابقة لبحثك.'), findsOneWidget);
  });

  testWidgets(
    'adding puts the medicine in the cart for this pharmacy only, at its price',
    (tester) async {
      _server();
      await pumpScreen(tester, const PharmacyDetailScreen(pharmacyId: 1));
      expect(find.text('عرض السلة'), findsNothing);

      await tester.tap(find.widgetWithText(FilledButton, 'أضف للسلة').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'أضف للسلة').first);
      await tester.pumpAndSettle();

      final lines = CartStore.instance.items;
      expect(lines, hasLength(1));
      expect(lines.single.medicine.name, 'باراسيتامول');
      expect(lines.single.quantity, 2);
      expect(lines.single.unitPrice, 12.5);
      expect(lines.single.pharmacyId, 1);
      expect(lines.single.pharmacyName, 'صيدلية الأمل');
      // the basket bar summarises just this pharmacy's items
      expect(find.text('2 من هذه الصيدلية · 25.00 ₪'), findsOneWidget);
      expect(find.text('عرض السلة'), findsOneWidget);
    },
  );

  testWidgets(
    "items from another pharmacy are not counted in this one's basket bar",
    (tester) async {
      _server();
      CartStore.instance.addOrIncrement(
        medicine: const Medicine(
          id: '9',
          name: 'دواء آخر',
          genericName: 'Other',
          strength: '1 ملغ',
          category: 'x',
          requiresPrescription: false,
        ),
        offer: const PharmacyOffer(
          pharmacyId: 2,
          pharmacyName: 'صيدلية الندى',
          area: 'نابلس',
          price: 4,
          available: true,
        ),
      );
      await pumpScreen(tester, const PharmacyDetailScreen(pharmacyId: 1));

      expect(find.text('عرض السلة'), findsNothing);
    },
  );

  testWidgets('says so when the pharmacy has no medicines listed', (
    tester,
  ) async {
    _server(medicines: []);
    await pumpScreen(tester, const PharmacyDetailScreen(pharmacyId: 1));

    expect(find.text('لم تضف هذه الصيدلية أي أدوية بعد.'), findsOneWidget);
  });

  testWidgets('in English the page and the buttons are translated', (
    tester,
  ) async {
    _server();
    await pumpScreen(
      tester,
      const PharmacyDetailScreen(pharmacyId: 1),
      language: 'en',
    );

    expect(find.text('Open now'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Medicines'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Hours & delivery'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Add to cart'), findsNWidgets(2));
    expect(find.text('Prescription required'), findsOneWidget);
  });

  testWidgets(
    'shelf medicine cards reflow on phone and align by text direction on wider screens',
    (tester) async {
      const sizes = [Size(390, 900), Size(800, 1024), Size(1280, 900)];
      final pharmacy = pharmacyJson();
      CartStore.instance.addOrIncrement(
        medicine: const Medicine(
          id: 'responsive-test',
          name: 'Test medicine',
          genericName: 'Test ingredient',
          strength: '10 mg',
          category: 'Test',
          requiresPrescription: false,
        ),
        offer: PharmacyOffer(
          pharmacyId: 1,
          pharmacyName: pharmacy['name'] as String,
          area: pharmacy['area'] as String,
          price: 12.5,
          available: true,
        ),
      );

      for (final language in ['en', 'ar']) {
        for (final size in sizes) {
          _server();
          await pumpScreen(
            tester,
            const PharmacyDetailScreen(pharmacyId: 1),
            size: size,
            language: language,
          );

          expect(tester.takeException(), isNull);
          expect(find.textContaining('12.50'), findsWidgets);

          final medicine = tester.getRect(find.textContaining('Paracetamol'));
          // The basket action is first; the next button belongs to the first shelf item.
          final addButton = tester.getRect(find.byType(FilledButton).at(1));
          if (size.width <= 520) {
            expect(addButton.top, greaterThan(medicine.bottom));
          } else if (language == 'en') {
            expect(addButton.center.dx, greaterThan(medicine.center.dx));
          } else {
            expect(addButton.center.dx, lessThan(medicine.center.dx));
          }

          if (language == 'en') {
            final basketSummary = tester.getRect(
              find.textContaining('from this pharmacy'),
            );
            final viewCart = tester.getRect(
              find.widgetWithText(FilledButton, 'View cart'),
            );
            if (size.width <= 520) {
              expect(viewCart.top, greaterThan(basketSummary.bottom));
            } else {
              expect(viewCart.center.dx, greaterThan(basketSummary.center.dx));
            }
          }

          if (language == 'en') {
            for (final tab in [
              'About',
              'Hours & delivery',
              'Reviews',
              'Medicines',
            ]) {
              await tester.tap(find.widgetWithText(ChoiceChip, tab));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull, reason: '$tab at $size');
            }
          }
        }
      }
    },
  );
}
