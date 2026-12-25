import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/medicine.dart';
import 'package:shifa_app/screens/patient/medicine_detail_screen.dart';

import 'support/test_support.dart';

const _panadol = Medicine(
  id: '1',
  name: 'بنادول',
  genericName: 'Paracetamol',
  strength: '500 ملغ',
  category: 'مسكنات',
  requiresPrescription: false,
  offerCount: 0,
);

Map<String, dynamic> _alt(int id, String name, {int offers = 0, double? price, bool rx = false, String generic = 'Paracetamol'}) => {
  'id': id,
  'name': name,
  'genericName': generic,
  'strength': '500 ملغ',
  'category': 'مسكنات',
  'requiresPrescription': rx,
  'availableOffers': offers,
  'lowestPrice': price,
};

FakeServer _server({List<Map<String, dynamic>> same = const [], List<Map<String, dynamic>> similar = const [], bool fail = false}) {
  final server = FakeServer()..on('GET', '/medicines/1/offers', json: []);
  if (fail) {
    server.on('GET', '/medicines/1/alternatives', status: 500, json: {'error': 'boom'});
  } else {
    server.on('GET', '/medicines/1/alternatives', json: {
      'medicine': {'id': 1, 'name': 'بنادول', 'genericName': 'Paracetamol', 'category': 'مسكنات', 'requiresPrescription': false},
      'sameIngredient': same,
      'sameCategory': similar,
    });
  }
  return server;
}

void main() {
  testWidgets('lists same-ingredient products with their stock and price', (tester) async {
    signedOut();
    _server(same: [
      _alt(2, 'أكامول', offers: 2, price: 8),
      _alt(3, 'براند إكس', offers: 0, rx: true),
    ]);
    await pumpScreen(tester, const MedicineDetailScreen(medicine: _panadol), size: const Size(1100, 3000));
    expect(find.text('بدائل الدواء'), findsOneWidget);
    expect(find.text('أكامول'), findsOneWidget);
    expect(find.textContaining('متوفر في 2 صيدلية'), findsOneWidget);
    expect(find.textContaining('8.00'), findsWidgets);
    expect(find.text('براند إكس'), findsOneWidget);
    expect(find.text('غير متوفر حاليًا'), findsOneWidget);
    expect(find.text('يتطلب وصفة'), findsOneWidget);
    // No caution box when there is nothing from a different ingredient.
    expect(find.textContaining('ليست بدائل مباشرة'), findsNothing);
  });

  testWidgets('other ingredients come with a caution that they are not like-for-like', (tester) async {
    signedOut();
    _server(similar: [_alt(4, 'بروفين', offers: 1, price: 12, generic: 'Ibuprofen')]);
    await pumpScreen(tester, const MedicineDetailScreen(medicine: _panadol), size: const Size(1100, 3000));
    expect(find.text('بروفين'), findsOneWidget);
    expect(find.textContaining('ليست بدائل مباشرة'), findsOneWidget);
  });

  testWidgets('says so when there are no alternatives', (tester) async {
    signedOut();
    _server();
    await pumpScreen(tester, const MedicineDetailScreen(medicine: _panadol), size: const Size(1100, 3000));
    expect(find.text('لا توجد بدائل مسجلة لهذا الدواء حاليًا.'), findsOneWidget);
  });

  testWidgets('a failing request leaves the rest of the page alone', (tester) async {
    signedOut();
    _server(fail: true);
    await pumpScreen(tester, const MedicineDetailScreen(medicine: _panadol), size: const Size(1100, 3000));
    expect(find.text('بدائل الدواء'), findsNothing);
    expect(find.text('مقارنة جميع العروض'), findsOneWidget);
  });

  testWidgets('tapping an alternative opens its own page', (tester) async {
    signedOut();
    final server = _server(same: [_alt(2, 'أكامول', offers: 1, price: 8)]);
    server.on('GET', '/medicines/2/offers', json: []);
    server.on('GET', '/medicines/2/alternatives', json: {
      'medicine': {'id': 2, 'name': 'أكامول', 'genericName': 'Paracetamol', 'category': 'مسكنات', 'requiresPrescription': false},
      'sameIngredient': [],
      'sameCategory': [],
    });
    await pumpScreen(tester, const MedicineDetailScreen(medicine: _panadol), size: const Size(1100, 3000));
    await tester.tap(find.text('أكامول'));
    await tester.pumpAndSettle();
    expect(server.calls('GET', '/medicines/2/offers'), hasLength(1));
  });

  for (final size in const [Size(390, 3000), Size(1280, 2400)]) {
    for (final language in const ['ar', 'en']) {
      testWidgets('fits at ${size.width.toInt()} in $language', (tester) async {
        signedOut();
        _server(same: [_alt(2, 'Acamol', offers: 2, price: 8), _alt(3, 'Brand X', rx: true)], similar: [_alt(4, 'Brufen', offers: 1, price: 12, generic: 'Ibuprofen')]);
        await pumpScreen(tester, const MedicineDetailScreen(medicine: _panadol), size: size, language: language);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
