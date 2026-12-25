import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/screens/patient/health_readings_screen.dart';

import 'support/test_support.dart';

Map<String, dynamic> _reading(
  int id,
  String kind,
  num value,
  String level, {
  num? value2,
  String? context,
  String time = '2026-12-20T08:00',
  String? note,
}) => {
  'id': id,
  'kind': kind,
  'value': value,
  'value2': value2,
  'context': context,
  'note': note,
  'measuredAt': time,
  'level': level,
};

Map<String, dynamic> _data(List<Map<String, dynamic>> items, Map<String, dynamic> summary) => {
  'days': 30,
  'items': items,
  'summary': summary,
};

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('asks a visitor to sign in', (tester) async {
    signedOut();
    FakeServer();
    await pumpScreen(tester, const HealthReadingsScreen());
    expect(find.text('سجّل الدخول للمتابعة'), findsOneWidget);
  });

  testWidgets('no readings invites the first one', (tester) async {
    await signInAs('patient');
    final server = FakeServer()..on('GET', '/health-readings', json: _data([], {}));
    await pumpScreen(tester, const HealthReadingsScreen());
    expect(find.textContaining('لا توجد قراءات السكر'), findsOneWidget);
    final asked = server.calls('GET', '/health-readings').single.url.queryParameters;
    expect(asked, {'days': '30', 'kind': 'glucose'});
  });

  testWidgets('shows the latest reading, the average and each reading with its level', (tester) async {
    await signInAs('patient');
    final latest = _reading(2, 'glucose', 130, 'high', context: 'fasting', time: '2026-12-21T07:30');
    FakeServer().on(
      'GET',
      '/health-readings',
      json: _data(
        [latest, _reading(1, 'glucose', 95, 'normal', context: 'fasting', note: 'قبل الفطور')],
        {
          'glucose': {'count': 2, 'latest': latest, 'average': 112.5, 'average2': null, 'outOfRange': 1},
        },
      ),
    );
    await pumpScreen(tester, const HealthReadingsScreen());
    expect(find.text('آخر قراءة'), findsOneWidget);
    expect(find.textContaining('112.5'), findsOneWidget);
    expect(find.text('مرتفع'), findsWidgets);
    expect(find.text('طبيعي'), findsOneWidget);
    expect(find.textContaining('قبل الفطور'), findsOneWidget);
    expect(find.byType(ReadingsChart), findsOneWidget);
    expect(find.textContaining('صائم 70–99'), findsOneWidget);
    expect(find.textContaining('ليست تشخيصًا'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a very high blood pressure shows what to do now', (tester) async {
    await signInAs('patient');
    final latest = _reading(3, 'blood_pressure', 185, 'very_high', value2: 110);
    FakeServer().on(
      'GET',
      '/health-readings',
      json: _data([latest], {
        'blood_pressure': {'count': 1, 'latest': latest, 'average': 185, 'average2': 110, 'outOfRange': 1},
      }),
    );
    await pumpScreen(tester, const HealthReadingsScreen());
    await _tap(tester, find.text('الضغط'));
    expect(find.textContaining('مرتفعة جدًا'), findsOneWidget);
    expect(find.textContaining('101'), findsOneWidget);
    expect(find.text('الانقباضي (الأعلى)'), findsOneWidget);
  });

  testWidgets('adds a blood pressure reading with both numbers', (tester) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on('GET', '/health-readings', json: _data([], {}))
      ..on('POST', '/health-readings', status: 201, json: _reading(9, 'blood_pressure', 120, 'raised', value2: 80));
    await pumpScreen(tester, const HealthReadingsScreen());
    await _tap(tester, find.text('إضافة قياس').first);
    await _tap(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('الضغط')));
    await tester.enterText(find.byKey(const ValueKey('reading-value')), '80');
    await tester.enterText(find.byKey(const ValueKey('reading-value2')), '120');
    await _tap(tester, find.text('حفظ'));
    expect(server.calls('POST', '/health-readings'), isEmpty);
    expect(find.text('أقل من الأعلى'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('reading-value')), '120');
    await tester.enterText(find.byKey(const ValueKey('reading-value2')), '80');
    await _tap(tester, find.text('حفظ'));
    expect(server.jsonOf(server.calls('POST', '/health-readings').single), {
      'kind': 'blood_pressure',
      'value': 120.0,
      'value2': 80.0,
    });
    expect(find.text('تم حفظ القياس.'), findsOneWidget);
  });

  testWidgets('a blood sugar reading says when it was taken', (tester) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on('GET', '/health-readings', json: _data([], {}))
      ..on('POST', '/health-readings', status: 201, json: _reading(9, 'glucose', 150, 'raised', context: 'after_meal'));
    await pumpScreen(tester, const HealthReadingsScreen());
    await _tap(tester, find.text('إضافة قياس').first);
    await tester.enterText(find.byKey(const ValueKey('reading-value')), '150');
    await _tap(tester, find.text('بعد الأكل بساعتين'));
    await _tap(tester, find.text('حفظ'));
    expect(server.jsonOf(server.calls('POST', '/health-readings').single), {
      'kind': 'glucose',
      'value': 150.0,
      'context': 'after_meal',
    });
  });

  testWidgets('fits a phone', (tester) async {
    await signInAs('patient');
    final latest = _reading(3, 'glucose', 101, 'raised', context: 'fasting');
    FakeServer().on(
      'GET',
      '/health-readings',
      json: _data([latest, _reading(2, 'glucose', 92, 'normal', context: 'fasting', time: '2026-12-19T08:00')], {
        'glucose': {'count': 2, 'latest': latest, 'average': 96.5, 'average2': null, 'outOfRange': 1},
      }),
    );
    await pumpScreen(tester, const HealthReadingsScreen(), size: const Size(390, 1600));
    expect(tester.takeException(), isNull);
  });
}
