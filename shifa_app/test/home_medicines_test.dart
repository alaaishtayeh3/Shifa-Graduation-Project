import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/home_medicine.dart';
import 'package:shifa_app/models/json_helpers.dart';
import 'package:shifa_app/models/medicine.dart';
import 'package:shifa_app/models/reminder.dart';
import 'package:shifa_app/screens/patient/home_medicines_screen.dart';
import 'package:shifa_app/screens/patient/medicine_detail_screen.dart';
import 'package:shifa_app/screens/patient/notifications_screen.dart';

import 'support/test_support.dart';

Map<String, dynamic> _item(int id, String name, String status, int days, {String? strength, String? notes, bool? donatable}) => {
  'id': id,
  'name': name,
  'strength': strength,
  'quantity': null,
  'notes': notes,
  'expiryDate': '2027-03-01',
  'status': status,
  'daysLeft': days,
  'donatable': donatable ?? status != 'expired',
};

Map<String, dynamic> _box(List<Map<String, dynamic>> items) => {
  'items': items,
  'summary': {
    'total': items.length,
    'expired': items.where((i) => i['status'] == 'expired').length,
    'soon': items.where((i) => i['status'] == 'soon').length,
  },
};

const _medicine = Medicine(
  id: '5',
  name: 'بنادول',
  genericName: 'Paracetamol',
  strength: '500 ملغ',
  category: 'مسكنات',
  requiresPrescription: false,
);

void main() {
  group('medicine box', () {
    testWidgets('asks a visitor to sign in', (tester) async {
      signedOut();
      FakeServer();
      await pumpScreen(tester, const HomeMedicinesScreen());
      expect(find.text('سجّل الدخول للمتابعة'), findsOneWidget);
    });

    testWidgets('an empty box invites the first medicine', (tester) async {
      await signInAs('patient');
      FakeServer().on('GET', '/home-medicines', json: _box([]));
      await pumpScreen(tester, const HomeMedicinesScreen());
      expect(find.text('الصندوق فارغ'), findsOneWidget);
    });

    testWidgets('shows each medicine with its status and a summary of the problems', (tester) async {
      await signInAs('patient');
      FakeServer().on('GET', '/home-medicines', json: _box([
        _item(1, 'شراب قديم', 'expired', -10),
        _item(2, 'أوجمنتين', 'soon', 20),
        _item(3, 'بنادول', 'ok', 200, strength: '500 ملغ', notes: 'في المطبخ'),
      ]));
      await pumpScreen(tester, const HomeMedicinesScreen());
      expect(find.text('1 منتهية الصلاحية'), findsOneWidget);
      expect(find.text('1 تنتهي قريبًا'), findsOneWidget);
      expect(find.text('منتهي منذ 10 يوم'), findsOneWidget);
      expect(find.text('تنتهي بعد 20 يوم'), findsOneWidget);
      expect(find.text('ساري'), findsOneWidget);
      expect(find.text('في المطبخ'), findsOneWidget);
    });

    testWidgets('an expired medicine warns against use and offers no donation', (tester) async {
      await signInAs('patient');
      FakeServer().on('GET', '/home-medicines', json: _box([_item(1, 'شراب قديم', 'expired', -1)]));
      await pumpScreen(tester, const HomeMedicinesScreen());
      expect(find.text('منتهي منذ يوم'), findsOneWidget);
      expect(find.textContaining('لا تستعمله ولا تتبرع به'), findsOneWidget);
      expect(find.text('تبرّع به'), findsNothing);
    });

    testWidgets('a medicine that expires today says so', (tester) async {
      await signInAs('patient');
      FakeServer().on('GET', '/home-medicines', json: _box([_item(1, 'أوجمنتين', 'soon', 0)]));
      await pumpScreen(tester, const HomeMedicinesScreen());
      expect(find.text('تنتهي صلاحيته اليوم'), findsOneWidget);
    });

    testWidgets('adding a medicine posts the form and reloads', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/home-medicines', json: _box([]))
        ..on('POST', '/home-medicines', status: 201, json: _item(9, 'بنادول', 'ok', 200));
      await pumpScreen(tester, const HomeMedicinesScreen());
      await tester.tap(find.widgetWithText(FilledButton, 'إضافة دواء').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'بنادول');
      await tester.enterText(find.byType(TextFormField).at(1), '2027-03-01');
      await tester.enterText(find.byType(TextFormField).at(2), '500 ملغ');
      await tester.tap(find.widgetWithText(FilledButton, 'إضافة').last);
      await tester.pumpAndSettle();
      final sent = server.jsonOf(server.calls('POST', '/home-medicines').single);
      expect(sent['name'], 'بنادول');
      expect(sent['expiryDate'], '2027-03-01');
      expect(sent['strength'], '500 ملغ');
      expect(sent['quantity'], isNull);
      expect(server.calls('GET', '/home-medicines'), hasLength(2));
    });

    testWidgets('a badly written date is refused before sending', (tester) async {
      await signInAs('patient');
      final server = FakeServer()..on('GET', '/home-medicines', json: _box([]));
      await pumpScreen(tester, const HomeMedicinesScreen());
      await tester.tap(find.widgetWithText(FilledButton, 'إضافة دواء').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'بنادول');
      await tester.enterText(find.byType(TextFormField).at(1), '01/03/2027');
      await tester.tap(find.widgetWithText(FilledButton, 'إضافة').last);
      await tester.pumpAndSettle();
      expect(find.text('اكتب التاريخ هكذا: 2027-01-31'), findsOneWidget);
      expect(server.calls('POST', '/home-medicines'), isEmpty);
    });

    testWidgets('editing sends a PUT with the changed date', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/home-medicines', json: _box([_item(3, 'بنادول', 'ok', 200)]))
        ..on('PUT', '/home-medicines/3', json: _item(3, 'بنادول', 'ok', 300));
      await pumpScreen(tester, const HomeMedicinesScreen());
      await tester.tap(find.byTooltip('تعديل'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(1), '2028-01-01');
      await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
      await tester.pumpAndSettle();
      expect(server.jsonOf(server.calls('PUT', '/home-medicines/3').single)['expiryDate'], '2028-01-01');
    });

    testWidgets('removing asks first', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/home-medicines', json: _box([_item(3, 'بنادول', 'ok', 200)]))
        ..on('DELETE', '/home-medicines/3', status: 204);
      await pumpScreen(tester, const HomeMedicinesScreen());
      await tester.tap(find.byTooltip('إزالة'));
      await tester.pumpAndSettle();
      expect(server.calls('DELETE', '/home-medicines/3'), isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'إزالة'));
      await tester.pumpAndSettle();
      expect(server.calls('DELETE', '/home-medicines/3'), hasLength(1));
    });

    testWidgets('"donate it" opens the donation form already filled in', (tester) async {
      await signInAs('patient');
      FakeServer()
        ..on('GET', '/home-medicines', json: _box([_item(3, 'بنادول', 'ok', 200, strength: '500 ملغ')]))
        ..on('GET', '/donations', json: []);
      await pumpScreen(tester, const HomeMedicinesScreen());
      await tester.tap(find.text('تبرّع به'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'بنادول'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '500 ملغ'), findsOneWidget);
    });

    testWidgets('fits a phone in both languages', (tester) async {
      for (final language in ['ar', 'en']) {
        await signInAs('patient');
        FakeServer().on('GET', '/home-medicines', json: _box([
          _item(1, 'شراب قديم بتركيز طويل جدًا لاختبار الالتفاف', 'expired', -10, notes: 'ملاحظة طويلة '),
          _item(2, 'أوجمنتين', 'soon', 20),
        ]));
        await pumpScreen(tester, const HomeMedicinesScreen(), size: const Size(390, 844), language: language);
        expect(tester.takeException(), isNull, reason: language);
      }
    });
  });

  group('notify me', () {
    Future<FakeServer> detail(WidgetTester tester, {bool signedIn = true, bool watching = false, List<Map<String, dynamic>> offers = const []}) async {
      if (signedIn) {
        await signInAs('patient');
      } else {
        signedOut();
      }
      final server = FakeServer()
        ..on('GET', '/medicines/5/offers', json: offers)
        ..on('GET', '/medicines/5/alternatives', json: {
          'medicine': {'id': 5, 'name': 'بنادول', 'genericName': 'Paracetamol', 'category': 'مسكنات', 'requiresPrescription': false},
          'sameIngredient': [],
          'sameCategory': [],
        })
        ..on('GET', '/watches/5', json: {'watching': watching})
        ..on('PUT', '/watches/5', json: {'watching': true})
        ..on('DELETE', '/watches/5', status: 204);
      await pumpScreen(tester, const MedicineDetailScreen(medicine: _medicine), size: const Size(1100, 3000));
      return server;
    }

    testWidgets('is offered when no pharmacy has the medicine', (tester) async {
      await detail(tester);
      expect(find.text('نبّهني عند التوفر'), findsOneWidget);
    });

    testWidgets('turning it on sends the request and says so', (tester) async {
      final server = await detail(tester);
      await tester.tap(find.text('نبّهني عند التوفر'));
      await tester.pumpAndSettle();
      expect(server.calls('PUT', '/watches/5'), hasLength(1));
      expect(find.text('إيقاف'), findsOneWidget);
      expect(find.textContaining('تتابع توفر هذا الدواء'), findsOneWidget);
    });

    testWidgets('remembers that it is already on, and can stop', (tester) async {
      final server = await detail(tester, watching: true);
      expect(find.text('إيقاف'), findsOneWidget);
      await tester.tap(find.text('إيقاف'));
      await tester.pumpAndSettle();
      expect(server.calls('DELETE', '/watches/5'), hasLength(1));
      expect(find.text('نبّهني عند التوفر'), findsOneWidget);
    });

    testWidgets('a visitor is sent to sign in instead', (tester) async {
      final server = await detail(tester, signedIn: false);
      expect(server.calls('GET', '/watches/5'), isEmpty);
      await tester.tap(find.text('نبّهني عند التوفر'));
      await tester.pumpAndSettle();
      expect(server.calls('PUT', '/watches/5'), isEmpty);
      expect(find.text('تسجيل الدخول إلى شفاء'), findsOneWidget);
    });

    testWidgets('is not shown when someone has it in stock', (tester) async {
      await detail(tester, offers: [
        {
          'pharmacyId': 1,
          'pharmacyName': 'صيدلية الشفاء',
          'area': 'رام الله',
          'price': 10,
          'available': true,
          'quantity': 5,
          'expiryDate': null,
          'requiresPrescription': false,
        },
      ]);
      expect(find.text('نبّهني عند التوفر'), findsNothing);
    });
  });

  group('alerts', () {
    PatientAlert alert(Map<String, dynamic> json) => PatientAlert.fromJson({'severity': 'info', 'scheduleId': 0, ...json});

    testWidgets('the messages for the new alert types', (tester) async {
      signedOut();
      FakeServer();
      await pumpScreen(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => SingleChildScrollView(
              child: Column(
                children: [
                  for (final t in [
                    alert({'type': 'medicine_expired', 'medicineName': 'Syrup'}),
                    alert({'type': 'medicine_expiring', 'medicineName': 'Syrup', 'daysLeft': 5}),
                    alert({'type': 'medicine_expiring', 'medicineName': 'Syrup', 'daysLeft': 0}),
                    alert({'type': 'medicine_available', 'medicineName': 'Panadol', 'availableOffers': 2, 'lowestPrice': 7.5}),
                    alert({'type': 'medicine_available', 'medicineName': 'Panadol', 'availableOffers': 1}),
                  ])
                    Text(t.message(context)),
                ],
              ),
            ),
          ),
        ),
        language: 'en',
      );
      expect(find.textContaining('has expired'), findsOneWidget);
      expect(find.textContaining('expires in 5 day'), findsOneWidget);
      expect(find.textContaining('expires today'), findsOneWidget);
      expect(find.textContaining('in stock at 2 pharmacies, from 7.50'), findsOneWidget);
      expect(find.textContaining('in stock at 1 pharmacy.'), findsOneWidget);
    });

    testWidgets('vaccine alerts read well and open the vaccinations page', (tester) async {
      await signInAs('patient');
      FakeServer()
        ..on('GET', '/announcements', json: [])
        ..on('GET', '/watches', json: [])
        ..on('GET', '/children', json: [])
        ..on('GET', '/alerts', json: [
          {
            'type': 'vaccine_overdue', 'severity': 'warning', 'childId': 1, 'childName': 'لينا', 'overdueCount': 2,
            'vaccine': {'ar': 'السل (BCG)', 'en': 'Tuberculosis (BCG)'}, 'dose': {'ar': 'جرعة واحدة', 'en': 'Single dose'},
          },
          {
            'type': 'vaccine_due', 'severity': 'info', 'childId': 2, 'childName': 'سامي', 'daysLeft': 5, 'dueDate': '2027-01-10',
            'vaccine': {'ar': 'الحصبة', 'en': 'Measles'}, 'dose': {'ar': 'الجرعة 1', 'en': 'Dose 1'},
          },
        ]);
      await pumpScreen(tester, const NotificationsScreen());
      expect(find.textContaining('لدى لينا 2 جرعات تطعيم متأخرة، أولها السل (BCG)'), findsOneWidget);
      expect(find.textContaining('موعد تطعيم سامي (الحصبة) بعد 5'), findsOneWidget);
      expect(find.byIcon(Icons.vaccines_outlined), findsNWidgets(2));
      await tester.tap(find.byTooltip('تطعيمات الأطفال').first);
      await tester.pumpAndSettle();
      expect(find.text('تطعيمات الأطفال'), findsWidgets);
    });

    test('vaccine alert messages in English', () {
      final due = PatientAlert.fromJson({
        'type': 'vaccine_due', 'severity': 'info', 'childName': 'Sami', 'daysLeft': 0,
        'vaccine': {'ar': 'الحصبة', 'en': 'Measles'},
      });
      expect(due.isAboutVaccines, isTrue);
      expect(due.vaccine!.en, 'Measles');
      expect(due.scheduleId, 0);
    });

    testWidgets('the notifications page shows them and lists the watched medicines', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/announcements', json: [])
        ..on('GET', '/alerts', json: [
          {'type': 'medicine_expired', 'severity': 'urgent', 'homeMedicineId': 1, 'medicineName': 'شراب قديم'},
          {'type': 'medicine_available', 'severity': 'info', 'medicineId': 5, 'medicineName': 'بنادول', 'availableOffers': 2, 'lowestPrice': 7.5},
        ])
        ..on('GET', '/watches', json: [
          {'medicineId': 5, 'name': 'بنادول', 'strength': '500 ملغ', 'available': true, 'availableOffers': 2, 'lowestPrice': 7.5},
          {'medicineId': 6, 'name': 'أموكسيل', 'strength': null, 'available': false, 'availableOffers': 0, 'lowestPrice': null},
        ])
        ..on('DELETE', '/watches/6', status: 204);
      await pumpScreen(tester, const NotificationsScreen());
      expect(find.textContaining('انتهت صلاحية شراب قديم'), findsOneWidget);
      expect(find.textContaining('توفّر بنادول الآن'), findsOneWidget);
      expect(find.text('أدوية تنتظر توفرها'), findsOneWidget);
      expect(find.text('متوفر الآن'), findsOneWidget);
      expect(find.text('غير متوفر بعد'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'إيقاف').last);
      await tester.pumpAndSettle();
      expect(server.calls('DELETE', '/watches/6'), hasLength(1));
    });
  });

  test('the box model reads the server answer', () {
    final box = HomeMedicineBox.fromJson(_box([_item(1, 'a', 'expired', -3), _item(2, 'b', 'soon', 4)]));
    expect(box.items, hasLength(2));
    expect(box.expired, 1);
    expect(box.soon, 1);
    expect(box.items.first.status, ExpiryStatus.expired);
    expect(box.items.first.donatable, isFalse);
  });

  test('dates shown inside Arabic text are isolated so they keep their order', () {
    expect(ltr('2027-03-01'), '\u20662027-03-01\u2069');
    // The whole date-time is one left-to-right run, so the time stays after the date.
    expect(formatDateTime(DateTime(2026, 10, 30, 9, 5)), '\u20662026-10-30 09:05\u2069');
    expect(formatDateTime(null), '');
    // What is sent to the server must stay plain.
    expect(apiDate(DateTime(2026, 10, 30)), '2026-10-30');
  });
}
