import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/cart_item.dart';
import 'package:shifa_app/models/medicine.dart';
import 'package:shifa_app/models/prescription_reading.dart';
import 'package:shifa_app/screens/patient/checkout_screen.dart';
import 'package:shifa_app/screens/patient/prescription_reader_screen.dart';
import 'package:shifa_app/services/cart_store.dart';
import 'package:shifa_app/services/file_choice.dart';
import 'package:shifa_app/services/pending_prescription.dart';

import 'support/test_support.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

Map<String, dynamic> _match({bool same = true, int available = 2}) => {
  'id': 5,
  'name': 'أموكسيسيلين',
  'genericName': 'Amoxicillin',
  'strength': '500 ملغ · 12 كبسولة',
  'category': 'مضادات حيوية',
  'requiresPrescription': true,
  'offerCount': 2,
  'availableCount': available,
  'lowestPrice': available > 0 ? 15.0 : null,
  'match': same ? 'same' : 'related',
};

Map<String, dynamic> _reading({bool isPrescription = true}) => {
  'reading': {
    'isPrescription': isPrescription,
    'items': isPrescription
        ? [
            {
              'written': 'Amoxil 500mg caps',
              'name': 'Amoxil',
              'genericName': 'Amoxicillin',
              'strength': '500 mg',
              'form': 'capsule',
              'legible': true,
              'matches': [_match()],
            },
            {
              'written': 'Augmentin 1g',
              'name': 'Augmentin',
              'genericName': 'Amoxicillin + Clavulanic acid',
              'strength': '1 g',
              'form': 'tablet',
              'legible': true,
              'matches': [_match(same: false, available: 0)],
            },
            {
              'written': 'Ib...',
              'name': '',
              'genericName': '',
              'strength': '',
              'form': '',
              'legible': false,
              'matches': [],
            },
          ]
        : [],
    'notes': 'السطر الأخير غير واضح.',
    'confidence': 'medium',
  },
  'demo': false,
  'refused': false,
};

FakeServer _server({Object? reply, String provider = 'gemini'}) => FakeServer()
  ..on(
    'GET',
    '/health-assistant/status',
    json: {
      'provider': 'gemini',
      'prescriptionProvider': provider,
      'dailyLimit': 40,
      'maxMessageLength': 1500,
    },
  )
  ..on('POST', '/health-assistant/prescription', json: reply ?? _reading())
  ..on(
    'GET',
    '/medicines/5/offers',
    json: [
      {
        'pharmacyId': 2,
        'pharmacyName': 'صيدلية النور',
        'area': 'نابلس',
        'price': 18.0,
        'available': true,
      },
      {
        'pharmacyId': 1,
        'pharmacyName': 'صيدلية الأمل',
        'area': 'رام الله',
        'price': 15.0,
        'available': true,
      },
      {
        'pharmacyId': 3,
        'pharmacyName': 'صيدلية مغلقة',
        'area': 'جنين',
        'price': 10.0,
        'available': false,
      },
    ],
  );

void _setUp() {
  final original = FileChoice.pick;
  FileChoice.pick = ({required bool allowPdf}) async =>
      ChosenFile(name: 'rx.png', bytes: _png);
  addTearDown(() {
    FileChoice.pick = original;
    CartStore.instance.reset();
    PendingPrescription.instance.clear();
  });
}

Future<void> _pickAndRead(WidgetTester tester) async {
  await tester.tap(find.text('اختر ملفًا'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('اقرأ الوصفة'));
  await tester.pumpAndSettle();
}

void main() {
  test('the model reads lines, matches and the same/related flag', () {
    final reply = PrescriptionReply.fromJson(_reading());
    final lines = reply.reading!.lines;
    expect(lines, hasLength(3));
    expect(lines.first.title, 'Amoxil');
    expect(lines.first.matches.single.same, isTrue);
    expect(lines.first.matches.single.medicine.id, '5');
    expect(lines[1].matches.single.same, isFalse);
    expect(lines[2].title, 'Ib...');
    expect(
      PrescriptionReply.fromJson({'reading': null, 'refused': true}).reading,
      isNull,
    );
  });

  testWidgets('a visitor is asked to sign in', (tester) async {
    signedOut();
    _server();
    await pumpScreen(tester, const PrescriptionReaderScreen());
    expect(find.text('اختر ملفًا'), findsNothing);
  });

  testWidgets('reads the file and shows each line with its matches', (
    tester,
  ) async {
    await signInAs('patient');
    _setUp();
    final server = _server();
    await pumpScreen(tester, const PrescriptionReaderScreen());
    expect(find.textContaining('لا نقرأ تعليمات الجرعات'), findsOneWidget);
    expect(find.textContaining('نسخة تجريبية'), findsNothing);
    await _pickAndRead(tester);

    final upload = server
        .calls('POST', '/health-assistant/prescription')
        .single;
    final body = utf8.decode(upload.bodyBytes, allowMalformed: true);
    expect(body, contains('name="photo"; filename="rx.png"'));
    expect(body, contains('name="language"'));

    expect(find.text('قرأنا 3 أدوية'), findsOneWidget);
    expect(find.text('السطر الأخير غير واضح.'), findsOneWidget);
    expect(find.text('نفس الدواء'), findsOneWidget);
    expect(find.text('مشابه: تأكد مع الصيدلي'), findsOneWidget);
    expect(find.text('غير متوفر حاليًا'), findsOneWidget);
    expect(find.text('غير واضح'), findsOneWidget);
    expect(find.textContaining('لم نستطع قراءة هذا السطر'), findsOneWidget);
    expect(find.text('من 15.00 ₪'), findsOneWidget);
  });

  testWidgets(
    'choosing a pharmacy adds to the cart and keeps the prescription for checkout',
    (tester) async {
      await signInAs('patient');
      _setUp();
      _server();
      await pumpScreen(tester, const PrescriptionReaderScreen());
      await _pickAndRead(tester);

      await tester.tap(find.text('من 15.00 ₪'));
      await tester.pumpAndSettle();
      // Only pharmacies that have it, cheapest first.
      expect(find.text('صيدلية مغلقة'), findsNothing);
      final first = tester.getTopLeft(find.text('صيدلية الأمل'));
      final second = tester.getTopLeft(find.text('صيدلية النور'));
      expect(first.dy, lessThan(second.dy));
      await tester.tap(find.text('صيدلية الأمل'));
      await tester.pumpAndSettle();

      final line = CartStore.instance.items.single;
      expect(line.medicine.id, '5');
      expect(line.pharmacyId, 1);
      expect(PendingPrescription.instance.coversAny(['5']), isTrue);
      expect(PendingPrescription.instance.coversAny(['9']), isFalse);
      expect(find.text('الذهاب إلى السلة'), findsOneWidget);
    },
  );

  testWidgets('a file with no medicines says so', (tester) async {
    await signInAs('patient');
    _setUp();
    _server(reply: _reading(isPrescription: false));
    await pumpScreen(tester, const PrescriptionReaderScreen());
    await _pickAndRead(tester);
    expect(find.text('لم نجد أدوية في هذا الملف'), findsOneWidget);
  });

  testWidgets('demo mode is announced, and the phone layout fits', (
    tester,
  ) async {
    await signInAs('patient');
    _setUp();
    _server(provider: 'demo', reply: {..._reading(), 'demo': true});
    await pumpScreen(
      tester,
      const PrescriptionReaderScreen(),
      size: const Size(390, 2600),
    );
    expect(find.textContaining('نسخة تجريبية'), findsOneWidget);
    await _pickAndRead(tester);
    expect(find.text('نتيجة تجريبية'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('checkout', () {
    CartItem item(String id) => CartItem(
      medicine: Medicine(
        id: id,
        name: 'أموكسيسيلين',
        genericName: 'Amoxicillin',
        strength: '500 ملغ',
        category: 'مضادات حيوية',
        requiresPrescription: true,
      ),
      unitPrice: 15,
      pharmacyName: 'صيدلية الأمل',
      pharmacyArea: 'رام الله',
      quantity: 1,
      pharmacyId: 1,
    );

    FakeServer checkoutServer() => FakeServer()
      ..on('GET', '/pharmacies/1', json: pharmacyJson())
      ..on(
        'POST',
        '/orders',
        status: 201,
        json: orderJson(
          id: 9,
          needsPrescription: true,
          status: 'awaiting_prescription',
        ),
      )
      ..on(
        'POST',
        '/orders/9/prescription',
        json: orderJson(id: 9, needsPrescription: true),
      )
      ..on('GET', '/orders/9', json: orderJson(id: 9, needsPrescription: true));

    testWidgets('the read prescription is attached to the order it fed', (
      tester,
    ) async {
      await signInAs('patient');
      _setUp();
      PendingPrescription.instance.attach(
        ChosenFile(name: 'rx.png', bytes: _png),
        '5',
      );
      final cart = CartStore.preview([item('5')]);
      final server = checkoutServer();
      await pumpScreen(tester, CheckoutScreen(items: cart.items, cart: cart));
      expect(find.textContaining('سنرفق الوصفة التي قرأتها'), findsOneWidget);
      await tester.tap(find.text('إرسال الطلب'));
      await tester.pumpAndSettle();
      final upload = server.calls('POST', '/orders/9/prescription').single;
      expect(
        utf8.decode(upload.bodyBytes, allowMalformed: true),
        contains('filename="rx.png"'),
      );
    });

    testWidgets('an order without medicines from it is left alone', (
      tester,
    ) async {
      await signInAs('patient');
      _setUp();
      PendingPrescription.instance.attach(
        ChosenFile(name: 'rx.png', bytes: _png),
        '77',
      );
      final cart = CartStore.preview([item('5')]);
      final server = checkoutServer();
      await pumpScreen(tester, CheckoutScreen(items: cart.items, cart: cart));
      expect(
        find.textContaining('بعد إرسال الطلب سيُطلب منك رفع الوصفة'),
        findsOneWidget,
      );
      await tester.tap(find.text('إرسال الطلب'));
      await tester.pumpAndSettle();
      expect(server.calls('POST', '/orders/9/prescription'), isEmpty);
    });
  });
}
