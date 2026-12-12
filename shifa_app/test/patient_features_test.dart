import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/main.dart';
import 'package:shifa_app/models/medicine.dart';
import 'package:shifa_app/screens/patient/account_screen.dart';
import 'package:shifa_app/screens/patient/assistant_screen.dart';
import 'package:shifa_app/screens/patient/medicine_donation_screen.dart';
import 'package:shifa_app/screens/patient/medicines_screen.dart';
import 'package:shifa_app/screens/patient/pharmacy_detail_screen.dart';
import 'package:shifa_app/screens/patient/pharmacy_directory_screen.dart';
import 'package:shifa_app/screens/patient/register_screen.dart';
import 'package:shifa_app/screens/patient/reminders_screen.dart';
import 'package:shifa_app/screens/patient/rewards_screen.dart';
import 'package:shifa_app/services/auth_session.dart';
import 'package:shifa_app/services/file_choice.dart';

import 'support/test_support.dart';

List<Map<String, dynamic>> _topicList() => [
  {'key': 'side_effects', 'title': {'ar': 'الآثار الجانبية', 'en': 'Side effects'}},
  {'key': 'dosage', 'title': {'ar': 'الجرعة وطريقة الاستعمال', 'en': 'Dosage and how to take it'}},
];

Map<String, dynamic> _answerJson({
  List<Map<String, dynamic>> sections = const [],
  Map<String, String>? message,
  List<Map<String, dynamic>> notInLabel = const [],
  Map<String, String>? caution,
}) => {
  'medicine': {'name': 'Ibuprofen', 'searchedAs': 'ibuprofen'},
  'source': {
    'name': 'U.S. FDA drug label, via openFDA',
    'labelTitle': 'Advil',
    'labelEffectiveDate': '20240115',
  },
  'disclaimer': {
    'ar': 'هذه المعلومات منقولة من النشرة الرسمية للدواء.',
    'en': 'This information is copied from the official FDA label.',
  },
  'availableTopics': _topicList(),
  'sections': sections,
  'notInLabel': notInLabel,
  'message': ?message,
  'caution': ?caution,
};

void main() {
  _remindersTests();
  _assistantTests();
  _donationsAndRewardsTests();
  _pharmacyTests();
  _accountTests();
}

// ------------------------------------------------------------------------------------------

void _remindersTests() {
  Map<String, dynamic> reminder() => {
    'id': 3,
    'medicineId': null,
    'medicineName': 'Aspirin',
    'dosage': '1 tablet',
    'startDate': '2026-10-01',
    'endDate': null,
    'dosesRemaining': 4,
    'notes': null,
    'active': true,
    'times': ['08:00', '20:00'],
  };

  FakeServer serverWithReminders() => FakeServer()
    ..on('GET', '/alerts', json: [
      {'type': 'low_supply', 'severity': 'warning', 'scheduleId': 3, 'medicineName': 'Aspirin', 'dosesRemaining': 4, 'daysLeft': 2},
    ])
    ..on('GET', '/reminders/today', json: {
      'date': '2026-10-30',
      'doses': [
        {'scheduleId': 3, 'medicineName': 'Aspirin', 'dosage': '1 tablet', 'time': '08:00', 'status': 'pending', 'overdue': true},
        {'scheduleId': 3, 'medicineName': 'Aspirin', 'dosage': '1 tablet', 'time': '20:00', 'status': 'taken', 'overdue': false},
      ],
    })
    ..on('GET', '/reminders', json: [reminder()])
    ..on('POST', '/reminders/3/doses', json: {'status': 'taken'});

  group('reminders', () {
    testWidgets('shows alerts, today\'s doses and my reminders', (tester) async {
      await signInAs('patient');
      serverWithReminders();
      await pumpScreen(tester, const RemindersScreen());

      expect(find.textContaining('Aspirin ما يكفي'), findsOneWidget);
      expect(find.text('جرعات اليوم'), findsOneWidget);
      expect(find.text('08:00'), findsWidgets);
      expect(find.text('فاتت — لم تُسجَّل'), findsOneWidget);
      expect(find.text('تم تناولها'), findsOneWidget);
      expect(find.text('كل تذكيراتي'), findsOneWidget);
      expect(find.text('المتبقي: 4 جرعة'), findsOneWidget);
    });

    testWidgets('records a dose as taken and refreshes', (tester) async {
      await signInAs('patient');
      final server = serverWithReminders();
      await pumpScreen(tester, const RemindersScreen());
      final loadsBefore = server.calls('GET', '/reminders/today').length;

      await tester.tap(find.byTooltip('تناولتها').first);
      await tester.pumpAndSettle();

      final sent = server.jsonOf(server.calls('POST', '/reminders/3/doses').single);
      expect(sent, {'time': '08:00', 'status': 'taken'});
      expect(server.calls('GET', '/reminders/today').length, loadsBefore + 1);
    });

    testWidgets('invites the patient to add the first reminder', (tester) async {
      await signInAs('patient');
      FakeServer()
        ..on('GET', '/alerts', json: [])
        ..on('GET', '/reminders/today', json: {'date': '2026-10-30', 'doses': []})
        ..on('GET', '/reminders', json: []);
      await pumpScreen(tester, const RemindersScreen());
      expect(find.text('لا توجد جرعات مجدولة اليوم.'), findsOneWidget);
      expect(find.text('أضف أول تذكير'), findsOneWidget);
    });

    testWidgets('adds a reminder with a dose time', (tester) async {
      await signInAs('patient');
      final server = serverWithReminders()
        ..on('POST', '/reminders', status: 201, json: reminder());
      await pumpScreen(tester, const RemindersScreen(), language: 'en');

      await tester.tap(find.text('New'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField, 'Medicine name'), 'Aspirin');

      // Saving without a time is refused.
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Add at least one dose time.'), findsOneWidget);
      expect(server.calls('POST', '/reminders'), isEmpty);

      await tester.tap(find.text('Add a time'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('08:00'), findsWidgets);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final sent = server.jsonOf(server.calls('POST', '/reminders').single);
      expect(sent['medicineName'], 'Aspirin');
      expect(sent['times'], ['08:00']);
    });

    testWidgets('pauses a reminder', (tester) async {
      await signInAs('patient');
      final server = serverWithReminders()..on('PUT', '/reminders/3', json: reminder());
      await pumpScreen(tester, const RemindersScreen());
      await tester.tap(find.text('إيقاف مؤقت'));
      await tester.pumpAndSettle();
      expect(server.jsonOf(server.calls('PUT', '/reminders/3').single), {'active': false});
    });

    testWidgets('asks a signed-out visitor to sign in', (tester) async {
      signedOut();
      FakeServer();
      await pumpScreen(tester, const RemindersScreen());
      expect(find.text('سجّل الدخول للمتابعة'), findsOneWidget);
    });
  });
}

// ------------------------------------------------------------------------------------------

void _assistantTests() {
  group('medicine assistant', () {
    testWidgets('quotes one topic of the label with its source and disclaimer', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/assistant/topics', json: _topicList())
        ..on('GET', '/assistant/search', json: _answerJson(sections: [
          {
            'key': 'side_effects',
            'title': {'ar': 'الآثار الجانبية', 'en': 'Side effects'},
            'text': 'Stomach upset and nausea have been reported.',
            'truncated': false,
          },
        ]));
      await pumpScreen(tester, const AssistantScreen());

      await tester.enterText(find.widgetWithText(TextField, 'الدواء'), 'ibuprofen');
      await tester.pump();
      await tester.tap(find.widgetWithText(ActionChip, 'الآثار الجانبية'));
      await tester.pumpAndSettle();

      final call = server.calls('GET', '/assistant/search').single;
      expect(call.url.queryParameters, {'name': 'ibuprofen', 'topic': 'side_effects'});
      expect(find.text('Stomach upset and nausea have been reported.'), findsOneWidget);
      expect(find.textContaining('نشرة FDA الرسمية (Advil) — 2024-01-15'), findsOneWidget);
      expect(find.text('هذه المعلومات منقولة من النشرة الرسمية للدواء.'), findsOneWidget);
    });

    testWidgets('topic buttons stay off until a medicine is chosen', (tester) async {
      await signInAs('patient');
      FakeServer().on('GET', '/assistant/topics', json: _topicList());
      await pumpScreen(tester, const AssistantScreen());
      final chip = tester.widget<ActionChip>(find.widgetWithText(ActionChip, 'الآثار الجانبية'));
      expect(chip.onPressed, isNull);
    });

    testWidgets('asks a typed question and shows a caution for a personal one', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/assistant/topics', json: _topicList())
        ..on('POST', '/assistant/ask', json: _answerJson(
          caution: {'ar': 'يبدو أن سؤالك يخص حالتك الشخصية.', 'en': 'This looks like a personal question.'},
          message: {'ar': 'لا تتضمن نشرة هذا الدواء قسمًا عن: الحمل.', 'en': 'The label has no section on pregnancy.'},
          notInLabel: [
            {'key': 'pregnancy', 'title': {'ar': 'الحمل', 'en': 'Pregnancy'}},
          ],
        ));
      await pumpScreen(tester, const AssistantScreen(initialMedicine: Medicine(
        id: '5',
        name: 'إيبوبروفين',
        genericName: 'Ibuprofen',
        strength: '400 ملغ',
        category: 'مسكنات',
        requiresPrescription: false,
      )));

      await tester.enterText(find.widgetWithText(TextField, 'أو اكتب سؤالك'), 'هل يمكنني أخذه وأنا حامل؟');
      await tester.tap(find.byTooltip('اسأل'));
      await tester.pumpAndSettle();

      final sent = server.jsonOf(server.calls('POST', '/assistant/ask').single);
      expect(sent['medicineId'], 5);
      expect(sent['question'], 'هل يمكنني أخذه وأنا حامل؟');
      expect(find.text('يبدو أن سؤالك يخص حالتك الشخصية.'), findsOneWidget);
      expect(find.text('لا تتضمن نشرة هذا الدواء قسمًا عن: الحمل.'), findsOneWidget);
    });

    testWidgets('a catalog medicine is looked up by its id', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/assistant/topics', json: _topicList())
        ..on('GET', '/assistant/medicines/5', json: _answerJson(sections: [
          {'key': 'dosage', 'title': {'ar': 'الجرعة وطريقة الاستعمال', 'en': 'Dosage and how to take it'}, 'text': 'Take 1 tablet every 6 hours.', 'truncated': true},
        ]));
      await pumpScreen(tester, const AssistantScreen(initialMedicine: Medicine(
        id: '5',
        name: 'إيبوبروفين',
        genericName: 'Ibuprofen',
        strength: '400 ملغ',
        category: 'مسكنات',
        requiresPrescription: false,
      )));
      await tester.tap(find.widgetWithText(ActionChip, 'الجرعة وطريقة الاستعمال'));
      await tester.pumpAndSettle();
      expect(server.calls('GET', '/assistant/medicines/5').single.url.queryParameters, {'topic': 'dosage'});
      expect(find.text('Take 1 tablet every 6 hours.'), findsOneWidget);
      expect(find.textContaining('تم اقتطاع النص الطويل'), findsOneWidget);
    });

    testWidgets('shows the server error when the FDA service is down', (tester) async {
      await signInAs('patient');
      FakeServer()
        ..on('GET', '/assistant/topics', json: _topicList())
        ..on('GET', '/assistant/search', status: 503, json: {'error': 'The FDA drug information service did not respond'});
      await pumpScreen(tester, const AssistantScreen());
      await tester.enterText(find.widgetWithText(TextField, 'الدواء'), 'ibuprofen');
      await tester.pump();
      await tester.tap(find.widgetWithText(ActionChip, 'الجرعة وطريقة الاستعمال'));
      await tester.pumpAndSettle();
      expect(find.textContaining('الخدمة الخارجية غير متاحة'), findsOneWidget);
    });

    testWidgets('always shows the safety banner, in English too', (tester) async {
      await signInAs('patient');
      FakeServer().on('GET', '/assistant/topics', json: _topicList());
      await pumpScreen(tester, const AssistantScreen(), language: 'en');
      expect(find.textContaining('For education only, not medical advice'), findsOneWidget);
      expect(find.widgetWithText(ActionChip, 'Side effects'), findsOneWidget);
    });
  });
}

// ------------------------------------------------------------------------------------------

void _donationsAndRewardsTests() {
  Map<String, dynamic> donation({String status = 'pending_review', String? note}) => {
    'id': 4,
    'donorName': 'Test',
    'medicineName': 'باراسيتامول',
    'strength': '500 ملغ',
    'form': 'أقراص',
    'quantity': '2 علب',
    'expiryDate': '2027-05-01',
    'storageConditions': 'مكان جاف',
    'notes': null,
    'approximateArea': 'رام الله',
    'hasPhoto': true,
    'status': status,
    'reviewNote': note,
    'createdAt': '2026-10-30T10:00:00.000Z',
  };

  group('donations', () {
    testWidgets('sends a donation with a photo to the server', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('POST', '/donations', status: 201, json: donation())
        ..on('GET', '/donations', json: [donation()]);
      FileChoice.pick = ({required bool allowPdf}) async {
        expect(allowPdf, isFalse); // a package photo cannot be a PDF
        return ChosenFile(name: 'box.png', bytes: Uint8List.fromList([9, 9, 9]));
      };
      await pumpScreen(tester, const MedicineDonationScreen());

      // An empty form is refused.
      await tester.ensureVisible(find.text('إرسال طلب التبرع'));
      await tester.tap(find.text('إرسال طلب التبرع'));
      await tester.pumpAndSettle();
      expect(find.text('يرجى تحديد تاريخ انتهاء الصلاحية.'), findsOneWidget);
      expect(server.calls('POST', '/donations'), isEmpty);

      await tester.enterText(find.widgetWithText(TextFormField, 'اسم الدواء'), 'باراسيتامول');
      await tester.enterText(find.widgetWithText(TextFormField, 'التركيز'), '500 ملغ');
      await tester.enterText(find.widgetWithText(TextFormField, 'الكمية'), '2 علب');
      await tester.enterText(find.widgetWithText(TextFormField, 'ظروف التخزين'), 'مكان جاف');
      await tester.enterText(find.widgetWithText(TextFormField, 'المنطقة التقريبية للتبرع'), 'رام الله');
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('أقراص').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('تاريخ انتهاء الصلاحية'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حسنًا'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('صورة العبوة (اختياري)'));
      await tester.pumpAndSettle();
      expect(find.text('box.png'), findsOneWidget);

      await tester.ensureVisible(find.text('إرسال طلب التبرع'));
      await tester.tap(find.text('إرسال طلب التبرع'));
      await tester.pumpAndSettle();

      final upload = server.calls('POST', '/donations').single;
      expect(upload.headers['content-type'], startsWith('multipart/form-data'));
      final body = latin1.decode(upload.bodyBytes);
      expect(body, contains('name="medicineName"'));
      expect(body, contains('name="form"'));
      expect(body, contains('filename="box.png"'));
      expect(body, contains('image/png'));
      // It then shows the list of my donations with the new one.
      expect(find.text('باراسيتامول'), findsOneWidget);
      expect(find.text('بانتظار المراجعة'), findsOneWidget);
    });

    testWidgets('lists my donations, shows the reviewer\'s note and withdraws a pending one', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/donations', json: [donation(), donation(status: 'rejected', note: 'العبوة تالفة')])
        ..on('DELETE', '/donations/4', status: 204);
      await pumpScreen(tester, const MedicineDonationScreen());
      await tester.tap(find.text('تبرعاتي'));
      await tester.pumpAndSettle();

      expect(find.text('مرفوض'), findsOneWidget);
      expect(find.textContaining('العبوة تالفة'), findsOneWidget);
      // Only the pending one can be withdrawn.
      expect(find.text('سحب الطلب'), findsOneWidget);
      await tester.tap(find.text('سحب الطلب'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('سحب').last);
      await tester.pumpAndSettle();
      expect(server.calls('DELETE', '/donations/4').length, 1);
    });

    testWidgets('keeps the safety notice and asks to sign in', (tester) async {
      signedOut();
      FakeServer();
      await pumpScreen(tester, const MedicineDonationScreen());
      expect(find.text('التبرع لا يعني قبول الدواء'), findsOneWidget);
      expect(find.text('سجّل الدخول للمتابعة'), findsOneWidget);
    });
  });

  group('rewards', () {
    testWidgets('shows the balance, the rules and the history', (tester) async {
      await signInAs('patient');
      FakeServer().on('GET', '/rewards', json: {
        'balance': 60,
        'rules': [
          {'reason': 'order_completed', 'points': 10},
          {'reason': 'donation_accepted', 'points': 50},
        ],
        'history': [
          {'id': 2, 'points': 50, 'reason': 'donation_accepted', 'refId': 4, 'createdAt': '2026-10-30T10:00:00.000Z'},
          {'id': 1, 'points': 10, 'reason': 'order_completed', 'refId': 7, 'createdAt': '2026-10-29T10:00:00.000Z'},
        ],
      });
      await pumpScreen(tester, const RewardsScreen());
      expect(find.text('60 نقطة'), findsOneWidget);
      expect(find.text('+10 نقطة'), findsOneWidget);
      expect(find.text('+50 نقطة'), findsOneWidget);
      expect(find.text('إتمام الطلب رقم 7'), findsOneWidget);
      expect(find.text('قبول التبرع رقم 4'), findsOneWidget);
    });

    testWidgets('a new user has no points yet', (tester) async {
      await signInAs('patient');
      FakeServer().on('GET', '/rewards', json: {'balance': 0, 'rules': [], 'history': []});
      await pumpScreen(tester, const RewardsScreen(), language: 'en');
      expect(find.text('0 points'), findsOneWidget);
      expect(find.text("You haven't earned any points yet."), findsOneWidget);
    });
  });
}

// ------------------------------------------------------------------------------------------

void _pharmacyTests() {
  group('pharmacies', () {
    testWidgets('medicine search empty state clears the query', (tester) async {
      final server = FakeServer()..on('GET', '/medicines', json: []);
      await pumpScreen(
        tester,
        const MedicinesScreen(query: 'unknown medicine'),
        language: 'en',
      );

      expect(find.text('No medicines match your search.'), findsOneWidget);
      await tester.tap(find.text('Clear search'));
      await tester.pumpAndSettle();
      expect(find.text('There are no medicines to show right now.'), findsOneWidget);
      expect(server.calls('GET', '/medicines').length, 2);
    });

    testWidgets('the directory lists pharmacies with status, delivery and rating, and filters by area', (tester) async {
      FakeServer().on('GET', '/pharmacies', json: [
        pharmacyJson(),
        {...pharmacyJson(id: 2), 'name': 'صيدلية الندى', 'area': 'نابلس', 'deliveryAvailable': false, 'openNow': false, 'averageRating': null, 'ratingCount': 0},
      ]);
      await pumpScreen(tester, const PharmacyDirectoryScreen());

      expect(find.text('صيدلية الأمل'), findsOneWidget);
      expect(find.text('صيدلية الندى'), findsOneWidget);
      expect(find.text('مفتوحة الآن'), findsOneWidget);
      expect(find.text('مغلقة الآن'), findsOneWidget);
      expect(find.textContaining('4.5 (2)'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'نابلس'));
      await tester.pumpAndSettle();
      expect(find.text('صيدلية الأمل'), findsNothing);
      expect(find.text('صيدلية الندى'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'كل المناطق'));
      await tester.tap(find.widgetWithText(FilterChip, 'يوصّل فقط'));
      await tester.pumpAndSettle();
      expect(find.text('صيدلية الندى'), findsNothing);
      expect(find.text('صيدلية الأمل'), findsOneWidget);
    });

    testWidgets('directory empty filter state can clear the filters', (tester) async {
      FakeServer().on('GET', '/pharmacies', json: [pharmacyJson(delivery: false)]);
      await pumpScreen(tester, const PharmacyDirectoryScreen(), language: 'en');
      await tester.tap(find.widgetWithText(FilterChip, 'Delivers'));
      await tester.pumpAndSettle();

      expect(find.text('No pharmacies match.'), findsOneWidget);
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(find.text('No pharmacies match.'), findsNothing);
      expect(find.text('Clear filters'), findsNothing);
    });

    testWidgets('the details page shows contact, hours, delivery zones and reviews', (tester) async {
      FakeServer()
        ..on('GET', '/pharmacies/1', json: pharmacyJson())
        ..on('GET', '/pharmacies/1/ratings', json: {
          'average': 4.5,
          'count': 2,
          'breakdown': {'1': 0, '2': 0, '3': 0, '4': 1, '5': 1},
          'ratings': [
            {'id': 2, 'stars': 5, 'comment': 'خدمة ممتازة', 'createdAt': '2026-10-30T10:00:00.000Z', 'reviewer': 'سارة'},
            {'id': 1, 'stars': 4, 'comment': null, 'createdAt': '2026-10-29T10:00:00.000Z', 'reviewer': 'أحمد'},
          ],
        });
      await pumpScreen(tester, const PharmacyDetailScreen(pharmacyId: 1));

      Future<void> openTab(String label) async {
        await tester.tap(find.widgetWithText(ChoiceChip, label));
        await tester.pumpAndSettle();
      }

      await openTab('عن الصيدلية');
      expect(find.text('شارع الإرسال'), findsWidgets);
      expect(find.text('02-000-0001'), findsWidgets);
      await openTab('الدوام والتوصيل');
      expect(find.text('الأحد'), findsOneWidget);
      expect(find.text('08:30 - 21:00'), findsOneWidget);
      expect(find.text('مغلقة'), findsOneWidget); // Friday
      expect(find.text('رسوم التوصيل 5.00 ₪'), findsOneWidget);
      await openTab('التقييمات');
      expect(find.text('خدمة ممتازة'), findsOneWidget);
      expect(find.text('سارة'), findsOneWidget);
    });

    testWidgets('says when a pharmacy has not published hours or reviews', (tester) async {
      FakeServer()
        ..on('GET', '/pharmacies/1', json: {...pharmacyJson(delivery: false, zones: const []), 'hours': [], 'openNow': null, 'ratingCount': 0, 'averageRating': null})
        ..on('GET', '/pharmacies/1/ratings', json: {'average': null, 'count': 0, 'breakdown': {}, 'ratings': []});
      await pumpScreen(tester, const PharmacyDetailScreen(pharmacyId: 1));
      await tester.tap(find.widgetWithText(ChoiceChip, 'الدوام والتوصيل'));
      await tester.pumpAndSettle();
      expect(find.text('لم تنشر الصيدلية ساعات عملها بعد.'), findsOneWidget);
      expect(find.text('لا يوجد توصيل من هذه الصيدلية حاليًا.'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'التقييمات'));
      await tester.pumpAndSettle();
      expect(find.textContaining('لا توجد تقييمات بعد'), findsOneWidget);
    });
  });
}

// ------------------------------------------------------------------------------------------

void _accountTests() {
  group('register', () {
    testWidgets('checks the form before sending it', (tester) async {
      signedOut();
      final server = FakeServer();
      await pumpScreen(tester, const RegisterScreen());

      await tester.tap(find.widgetWithText(FilledButton, 'إنشاء حساب'));
      await tester.pumpAndSettle();
      expect(find.text('أدخل اسمك.'), findsOneWidget);
      expect(find.text('أدخل بريدًا إلكترونيًا صحيحًا.'), findsOneWidget);
      expect(find.textContaining('كلمة المرور قصيرة'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, 'الاسم'), 'سارة');
      await tester.enterText(find.widgetWithText(TextFormField, 'البريد الإلكتروني'), 'sara@example.test');
      await tester.enterText(find.widgetWithText(TextFormField, 'كلمة المرور (8 أحرف على الأقل)'), 'password123');
      await tester.enterText(find.widgetWithText(TextFormField, 'تأكيد كلمة المرور'), 'different');
      await tester.tap(find.widgetWithText(FilledButton, 'إنشاء حساب'));
      await tester.pumpAndSettle();
      expect(find.text('كلمتا المرور غير متطابقتين.'), findsOneWidget);
      expect(server.calls('POST', '/auth/register'), isEmpty);
    });

    testWidgets('creates the account, signs in and opens the account page', (tester) async {
      final session = AuthSession(api: signedOutApi(), tokenStorage: memoryTokens());
      AuthSession.instance = session;
      final server = FakeServer()
        ..on('POST', '/auth/register', status: 201, json: {
          'token': 'new-token',
          'user': {'id': 9, 'name': 'سارة', 'email': 'sara@example.test', 'role': 'patient'},
        });
      await pumpScreen(tester, RegisterScreen(session: session));

      await tester.enterText(find.widgetWithText(TextFormField, 'الاسم'), 'سارة');
      await tester.enterText(find.widgetWithText(TextFormField, 'البريد الإلكتروني'), 'sara@example.test');
      await tester.enterText(find.widgetWithText(TextFormField, 'كلمة المرور (8 أحرف على الأقل)'), 'password123');
      await tester.enterText(find.widgetWithText(TextFormField, 'تأكيد كلمة المرور'), 'password123');
      await tester.tap(find.widgetWithText(FilledButton, 'إنشاء حساب'));
      await tester.pumpAndSettle();

      expect(server.jsonOf(server.calls('POST', '/auth/register').single), {
        'name': 'سارة',
        'email': 'sara@example.test',
        'password': 'password123',
      });
      expect(session.isAuthenticated, isTrue);
      expect(session.token, 'new-token');
      // The account page opened and shows the new user.
      expect(find.text('sara@example.test'), findsOneWidget);
    });

    testWidgets('says so when the email is already registered', (tester) async {
      final session = AuthSession(api: signedOutApi(), tokenStorage: memoryTokens());
      AuthSession.instance = session;
      FakeServer().on('POST', '/auth/register', status: 409, json: {'error': 'Email already registered'});
      await pumpScreen(tester, RegisterScreen(session: session));
      await tester.enterText(find.widgetWithText(TextFormField, 'الاسم'), 'سارة');
      await tester.enterText(find.widgetWithText(TextFormField, 'البريد الإلكتروني'), 'sara@example.test');
      await tester.enterText(find.widgetWithText(TextFormField, 'كلمة المرور (8 أحرف على الأقل)'), 'password123');
      await tester.enterText(find.widgetWithText(TextFormField, 'تأكيد كلمة المرور'), 'password123');
      await tester.tap(find.widgetWithText(FilledButton, 'إنشاء حساب'));
      await tester.pumpAndSettle();
      expect(find.text('هذا البريد الإلكتروني مسجّل مسبقًا.'), findsOneWidget);
      expect(session.isAuthenticated, isFalse);
    });
  });

  group('account and language', () {
    testWidgets('a pharmacy manager gets a link to the dashboard', (tester) async {
      await signInAs('pharmacy_admin');
      FakeServer();
      await pumpScreen(tester, const PatientAccountScreen());
      expect(find.text('لوحة مدير الصيدلية'), findsOneWidget);
    });

    testWidgets('the language chips switch the whole screen to English and back', (tester) async {
      await signInAs('patient');
      FakeServer();
      await pumpScreen(tester, const PatientAccountScreen(), size: const Size(420, 2600));
      expect(find.text('طلباتي'), findsOneWidget);

      await tester.tap(find.widgetWithText(ActionChip, 'English'));
      await tester.pumpAndSettle();
      expect(find.text('My orders'), findsOneWidget);
      expect(find.text('طلباتي'), findsNothing);

      // The English page is taller, so the chip can end up under the bottom bar.
      await tester.ensureVisible(find.widgetWithText(ActionChip, 'العربية'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ActionChip, 'العربية'));
      await tester.pumpAndSettle();
      expect(find.text('طلباتي'), findsOneWidget);
    });

    testWidgets('the whole app switches language and direction from the app bar', (tester) async {
      signedOut();
      FakeServer()
        ..on('GET', '/medicines', json: [])
        ..on('GET', '/pharmacies', json: [pharmacyJson()]);
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();
      // The app opens on the welcome page; a guest continues to the home page.
      await tester.tap(find.text('المتابعة كزائر'));
      await tester.pumpAndSettle();

      expect(find.text('الأدوية'), findsWidgets);
      expect(Directionality.of(tester.element(find.text('شفاء').first)), TextDirection.rtl);

      await tester.tap(find.byTooltip('Switch to English'));
      await tester.pumpAndSettle();
      expect(find.text('Medicines'), findsWidgets);
      expect(find.textContaining('Find your medicine'), findsOneWidget);
      expect(Directionality.of(tester.element(find.text('Medicines').first)), TextDirection.ltr);
      // The pharmacy from the server is shown on the home page.
      expect(find.text('صيدلية الأمل'), findsOneWidget);

      await tester.tap(find.byTooltip('التبديل إلى العربية'));
      await tester.pumpAndSettle();
      expect(find.textContaining('اعثر على دوائك'), findsOneWidget);
    });
  });
}
