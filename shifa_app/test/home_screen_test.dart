import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/screens/patient/home_screen.dart';

import 'support/test_support.dart';

Map<String, dynamic> _medicine(int id, String name, int offers, {bool rx = false}) => {
  'id': id,
  'name': name,
  'genericName': 'Generic $id',
  'strength': '500 ملغ',
  'category': 'مسكنات',
  'requiresPrescription': rx,
  'offerCount': offers,
};

Map<String, dynamic> _pharmacy(int id, String name, String area, {bool? open = true}) => {
  ...pharmacyJson(id: id),
  'name': name,
  'area': area,
  'openNow': open,
  'services': ['vaccines'],
};

FakeServer _server({
  List<Map<String, dynamic>>? doses,
  List<Map<String, dynamic>>? orders,
  List<Map<String, dynamic>>? announcements,
}) {
  final server = FakeServer()
    ..on('GET', '/medicines', json: [
      _medicine(1, 'باراسيتامول', 3),
      _medicine(2, 'أموكسيسيلين', 0, rx: true),
      _medicine(3, 'فيتامين C', 1),
    ])
    ..on('GET', '/pharmacies', json: [
      _pharmacy(1, 'صيدلية الأمل', 'نابلس'),
      _pharmacy(2, 'صيدلية الشفاء', 'رام الله', open: false),
    ])
    ..on('GET', '/reminders/today', json: {'date': '2026-12-13', 'doses': doses ?? const []})
    ..on('GET', '/orders', json: orders ?? const [])
    ..on('GET', '/announcements', json: announcements ?? const [])
    ..on('POST', '/reminders/1/doses', status: 201, json: <String, dynamic>{});
  return server;
}

Map<String, dynamic> _dose(int id, String name, String time, {String status = 'pending', bool overdue = false}) => {
  'scheduleId': id,
  'medicineName': name,
  'dosage': null,
  'time': time,
  'status': status,
  'overdue': overdue,
};

void main() {
  group('guest', () {
    testWidgets('sees the sign-in invitation, the steps and real data, but nothing personal', (tester) async {
      signedOut();
      final server = _server();
      await pumpScreen(tester, const HomeScreen());

      expect(find.textContaining('اعثر على دوائك'), findsOneWidget);
      expect(find.text('سجّل الدخول لتتابع طلباتك وتذكيراتك'), findsOneWidget);
      expect(find.text('كيف تستخدم شفاء؟'), findsOneWidget);
      expect(find.text('اليوم عندك'), findsNothing);
      // Personal data is never requested for a guest.
      expect(server.calls('GET', '/reminders/today'), isEmpty);
      expect(server.calls('GET', '/orders'), isEmpty);

      // A medicine with offers shows the count; one without says it is not available.
      expect(find.text('3 عروض'), findsOneWidget);
      expect(find.text('عرض واحد'), findsOneWidget);
      expect(find.text('غير متوفر حاليًا'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'قارن الأسعار'), findsNWidgets(2));
      // Pharmacies, with the areas taken from the list itself.
      expect(find.text('صيدلية الأمل'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'كل المناطق'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'نابلس'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'رام الله'), findsOneWidget);
    });

    testWidgets('choosing an area shows only its pharmacies', (tester) async {
      signedOut();
      _server();
      await pumpScreen(tester, const HomeScreen());
      expect(find.text('صيدلية الشفاء'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'نابلس'));
      await tester.pumpAndSettle();
      expect(find.text('صيدلية الأمل'), findsOneWidget);
      expect(find.text('صيدلية الشفاء'), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, 'كل المناطق'));
      await tester.pumpAndSettle();
      expect(find.text('صيدلية الشفاء'), findsOneWidget);
    });
  });

  group('signed-in patient', () {
    testWidgets('sees the next dose, the current order and the latest announcement', (tester) async {
      await signInAs('patient');
      _server(
        doses: [
          _dose(2, 'أوميبرازول', '21:00'),
          _dose(1, 'ميتفورمين', '08:00', overdue: true),
          _dose(3, 'فيتامين د', '07:00', status: 'taken'),
        ],
        orders: [
          orderJson(id: 55, status: 'preparing', total: 41.5),
          orderJson(id: 54, status: 'completed'),
        ],
        announcements: [
          {'id': 1, 'title': 'ساعات عمل العيد', 'body': 'تأكد من ساعات الدوام.', 'createdAt': '2026-12-10T10:00:00.000Z'},
        ],
      );
      await pumpScreen(tester, const HomeScreen());

      expect(find.text('اليوم عندك'), findsOneWidget);
      expect(find.text('سجّل الدخول لتتابع طلباتك وتذكيراتك'), findsNothing);
      expect(find.text('كيف تستخدم شفاء؟'), findsNothing);
      // The overdue dose comes first, and the other pending one is counted.
      expect(find.text('ميتفورمين'), findsOneWidget);
      expect(find.textContaining('08:00'), findsOneWidget);
      expect(find.textContaining('متأخرة'), findsOneWidget);
      expect(find.textContaining('و1 أخرى اليوم'), findsOneWidget);
      // Only the unfinished order is "current".
      expect(find.textContaining('قيد التجهيز'), findsOneWidget);
      expect(find.textContaining('41.50'), findsOneWidget);
      expect(find.text('ساعات عمل العيد'), findsOneWidget);
    });

    testWidgets('"Taken" saves the dose and reloads the list', (tester) async {
      await signInAs('patient');
      final server = _server(doses: [_dose(1, 'ميتفورمين', '08:00')]);
      await pumpScreen(tester, const HomeScreen());

      await tester.tap(find.widgetWithText(FilledButton, 'تناولتها'));
      await tester.pumpAndSettle();

      final call = server.calls('POST', '/reminders/1/doses').single;
      expect(server.jsonOf(call), {'time': '08:00', 'status': 'taken'});
      expect(server.calls('GET', '/reminders/today').length, 2);
    });

    testWidgets('says so when there is nothing to show', (tester) async {
      await signInAs('patient');
      _server();
      await pumpScreen(tester, const HomeScreen());
      expect(find.text('لا جرعات اليوم'), findsOneWidget);
      expect(find.text('لا طلبات حالية'), findsOneWidget);
      expect(find.text('إعلان من شفاء'), findsNothing);
    });

    testWidgets('a card that fails to load says so and can be retried', (tester) async {
      await signInAs('patient');
      final server = _server();
      server.on('GET', '/reminders/today', status: 500, json: {'error': 'boom'});
      await pumpScreen(tester, const HomeScreen());
      expect(find.text('تعذّر التحميل'), findsOneWidget);

      server.on('GET', '/reminders/today', json: {'date': '2026-12-13', 'doses': [_dose(1, 'ميتفورمين', '08:00')]});
      await tester.tap(find.text('تعذّر التحميل'));
      await tester.pumpAndSettle();
      expect(find.text('ميتفورمين'), findsOneWidget);
    });
  });

  group('layout', () {
    for (final size in [const Size(390, 800), const Size(820, 900), const Size(1280, 900)]) {
      for (final language in ['ar', 'en']) {
        for (final signedIn in [false, true]) {
          testWidgets('${size.width.toInt()}px $language ${signedIn ? 'patient' : 'guest'}: no overflow', (tester) async {
            if (signedIn) {
              await signInAs('patient');
            } else {
              signedOut();
            }
            _server(
              doses: [_dose(1, 'ميتفورمين', '08:00', overdue: true)],
              orders: [orderJson(id: 55, status: 'out_for_delivery')],
              announcements: [
                {'id': 1, 'title': 'ساعات عمل العيد', 'body': 'تأكد من ساعات الدوام قبل الزيارة وتابع الإعلانات.', 'createdAt': '2026-12-10T10:00:00.000Z'},
              ],
            );
            await pumpScreen(tester, const HomeScreen(), size: size, language: language);
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  });
}
