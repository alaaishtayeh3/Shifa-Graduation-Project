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
    json: medicines ??
        [
          _row(1, 'باراسيتامول', 'Paracetamol', 12.5),
          _row(2, 'أموكسيسيلين', 'Amoxicillin', 30, rx: true),
          _row(3, 'فيتامين C', 'Vitamin C', 8, available: false),
        ],
  )
  ..on('GET', '/pharmacies/1/ratings', json: {'average': null, 'count': 0, 'breakdown': {}, 'ratings': []});

void main() {
  setUp(() {
    final cart = CartStore.instance;
    for (final item in cart.items) {
      cart.remove(item);
    }
  });

  testWidgets("opens on the pharmacy's own shelf with its banner and prices", (tester) async {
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

  testWidgets('searching filters the shelf by brand or generic name', (tester) async {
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

  testWidgets('adding puts the medicine in the cart for this pharmacy only, at its price', (tester) async {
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
  });

  testWidgets("items from another pharmacy are not counted in this one's basket bar", (tester) async {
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
  });

  testWidgets('says so when the pharmacy has no medicines listed', (tester) async {
    _server(medicines: []);
    await pumpScreen(tester, const PharmacyDetailScreen(pharmacyId: 1));

    expect(find.text('لم تضف هذه الصيدلية أي أدوية بعد.'), findsOneWidget);
  });

  testWidgets('in English the page and the buttons are translated', (tester) async {
    _server();
    await pumpScreen(tester, const PharmacyDetailScreen(pharmacyId: 1), language: 'en');

    expect(find.text('Open now'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Medicines'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Hours & delivery'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Add to cart'), findsNWidgets(2));
    expect(find.text('Prescription required'), findsOneWidget);
  });

  testWidgets('works on a phone width without overflowing', (tester) async {
    _server();
    await pumpScreen(tester, const PharmacyDetailScreen(pharmacyId: 1), size: const Size(390, 900));

    expect(tester.takeException(), isNull);
    expect(find.text('باراسيتامول'), findsOneWidget);
  });
}
