import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/vaccination.dart';
import 'package:shifa_app/screens/patient/vaccinations_screen.dart';
import 'package:shifa_app/screens/patient/vaccine_assistant_screen.dart';

import 'support/test_support.dart';

Map<String, dynamic> _child() => {
  'id': 1,
  'name': 'لينا',
  'birthDate': '2026-08-01',
  'sex': 'female',
  'summary': {'total': 17, 'done': 0, 'overdue': 0, 'next': null},
};

Map<String, dynamic> _plan({bool official = false}) => {
  'child': _child(),
  'source': {'ar': 'جدول مرجعي تقريبي', 'en': 'A reference schedule', 'official': official},
  'summary': {'total': 17, 'done': 0, 'overdue': 0, 'next': null},
  'doses': [
    {
      'code': 'bcg',
      'vaccine': {'ar': 'السل', 'en': 'Tuberculosis'},
      'dose': {'ar': 'جرعة واحدة', 'en': 'Single dose'},
      'dueMonths': 0,
      'dueDate': '2026-08-01',
      'status': 'overdue',
      'givenOn': null,
      'note': null,
    },
  ],
};

FakeServer _server({String provider = 'gemini', bool emergency = false}) => FakeServer()
  ..on('GET', '/health-assistant/status', json: {'provider': provider, 'dailyLimit': 40, 'maxMessageLength': 1500})
  ..on(
    'POST',
    '/children/1/assistant',
    json: {
      'reply': emergency ? 'اتصل بالإسعاف على 101 فورًا.' : 'الجرعة القادمة هي الخماسي عند عمر شهرين.',
      'emergency': emergency,
      'demo': provider == 'demo',
      'refused': false,
    },
  );

Child _theChild() => Child.fromJson(_child());

void main() {
  testWidgets('the plan offers the assistant and opens it for this child', (tester) async {
    await signInAs('patient');
    _server().on('GET', '/children/1/vaccinations', json: _plan());
    await pumpScreen(tester, VaccinationPlanScreen(child: _theChild()));
    expect(find.text('اسأل مساعد التطعيمات'), findsOneWidget);
    await tester.tap(find.text('اسأل مساعد التطعيمات'));
    await tester.pumpAndSettle();
    expect(find.byType(VaccineAssistantScreen), findsOneWidget);
    expect(find.textContaining('اسأل عن تطعيمات لينا'), findsOneWidget);
    // The schedule is not the official one, so the assistant page says so too.
    expect(find.textContaining('ليس الجدول الرسمي لوزارة الصحة'), findsOneWidget);
  });

  testWidgets('with the official schedule the reference warning is not shown', (tester) async {
    await signInAs('patient');
    _server().on('GET', '/children/1/vaccinations', json: _plan(official: true));
    await pumpScreen(tester, VaccinationPlanScreen(child: _theChild()));
    await tester.tap(find.text('اسأل مساعد التطعيمات'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ليس الجدول الرسمي لوزارة الصحة'), findsNothing);
  });

  testWidgets('a suggested question goes to this child and the reply is shown', (tester) async {
    await signInAs('patient');
    final server = _server();
    await pumpScreen(tester, VaccineAssistantScreen(child: _theChild()));
    expect(find.textContaining('نسخة تجريبية'), findsNothing);
    await tester.tap(find.text('ما التطعيم القادم لطفلي ومتى؟'));
    await tester.pumpAndSettle();

    final sent = server.jsonOf(server.calls('POST', '/children/1/assistant').single);
    expect(sent['language'], 'ar');
    expect(sent['messages'], [
      {'role': 'user', 'content': 'ما التطعيم القادم لطفلي ومتى؟'},
    ]);
    expect(find.text('الجرعة القادمة هي الخماسي عند عمر شهرين.'), findsOneWidget);
    expect(find.text('محادثة جديدة'), findsOneWidget);

    await tester.tap(find.text('محادثة جديدة'));
    await tester.pumpAndSettle();
    expect(find.text('الجرعة القادمة هي الخماسي عند عمر شهرين.'), findsNothing);
    expect(find.text('ما التطعيم القادم لطفلي ومتى؟'), findsOneWidget);
  });

  testWidgets('an emergency reply is marked', (tester) async {
    await signInAs('patient');
    _server(emergency: true);
    await pumpScreen(tester, VaccineAssistantScreen(child: _theChild()));
    await tester.enterText(find.byType(TextField), 'صار عنده تورم بالوجه');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();
    expect(find.text('حالة طارئة محتملة'), findsOneWidget);
  });

  testWidgets('demo mode is announced, in English too', (tester) async {
    await signInAs('patient');
    _server(provider: 'demo');
    await pumpScreen(tester, VaccineAssistantScreen(child: _theChild()), language: 'en', size: const Size(390, 1400));
    expect(find.textContaining('Demo version'), findsOneWidget);
    expect(find.text("What is my child's next vaccine, and when?"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
