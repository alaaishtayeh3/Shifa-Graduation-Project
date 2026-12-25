import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/screens/patient/health_report_screen.dart';

import 'support/test_support.dart';

String _thisMonth() {
  final now = DateTime.now();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}';
}

Map<String, dynamic> _empty(String month) => {
  'month': month,
  'from': '$month-01',
  'to': '$month-10',
  'complete': false,
  'readings': <String, dynamic>{},
  'medicines': {'expected': 0, 'taken': 0, 'skipped': 0, 'missed': 0, 'rate': null, 'items': []},
  'vaccinations': {'children': 0, 'overdue': 0, 'due': 0},
  'homeBox': {'total': 0, 'expired': 0, 'soon': 0},
  'orders': {'placed': 0, 'completed': 0},
  'highlights': [
    {'level': 'info', 'code': 'nothing_recorded'},
  ],
};

Map<String, dynamic> _full(String month) => {
  ..._empty(month),
  'readings': {
    'blood_pressure': {
      'count': 2,
      'average': 150,
      'min': 115,
      'max': 185,
      'outOfRange': 1,
      'veryHigh': 1,
      'low': 0,
      'average2': 87.5,
      'max2': 100,
    },
    'glucose': {
      'count': 2,
      'average': 77.5,
      'min': 60,
      'max': 95,
      'outOfRange': 1,
      'veryHigh': 0,
      'low': 1,
      'byContext': {
        'fasting': {'count': 1, 'average': 95},
        'random': {'count': 1, 'average': 60},
      },
    },
    'weight': {
      'count': 2,
      'average': 78.8,
      'min': 77.5,
      'max': 80,
      'outOfRange': null,
      'veryHigh': 0,
      'low': 0,
      'change': -2.5,
    },
  },
  'medicines': {
    'expected': 10,
    'taken': 2,
    'skipped': 1,
    'missed': 7,
    'rate': 20,
    'items': [
      {'name': 'Metformin', 'expected': 10, 'taken': 2, 'skipped': 1, 'missed': 7, 'rate': 20},
    ],
  },
  'vaccinations': {'children': 1, 'overdue': 3, 'due': 0},
  'homeBox': {'total': 2, 'expired': 1, 'soon': 0},
  'orders': {'placed': 1, 'completed': 1},
  'highlights': [
    {'level': 'warning', 'code': 'bp_very_high', 'count': 1},
    {'level': 'warning', 'code': 'glucose_low', 'count': 1},
    {'level': 'attention', 'code': 'low_adherence', 'rate': 20},
    {'level': 'info', 'code': 'weight_change', 'change': -2.5},
  ],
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
    await pumpScreen(tester, const HealthReportScreen());
    expect(find.text('سجّل الدخول للمتابعة'), findsOneWidget);
  });

  testWidgets('an empty month invites recording and asks for this month', (tester) async {
    await signInAs('patient');
    final month = _thisMonth();
    final server = FakeServer()..on('GET', '/health-report', json: _empty(month));
    await pumpScreen(tester, const HealthReportScreen());
    expect(find.text('لا توجد بيانات لهذا الشهر بعد.'), findsOneWidget);
    expect(find.text('الشهر جارٍ: حتى اليوم'), findsOneWidget);
    expect(server.calls('GET', '/health-report').single.url.queryParameters, {'month': month});
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows highlights, readings and doses', (tester) async {
    await signInAs('patient');
    final month = _thisMonth();
    FakeServer().on('GET', '/health-report', json: _full(month));
    await pumpScreen(tester, const HealthReportScreen());
    expect(find.textContaining('قراءات ضغط مرتفعة جدًا: 1'), findsOneWidget);
    expect(find.textContaining('قراءات سكر منخفضة: 1'), findsOneWidget);
    expect(find.textContaining('20%، أقل من 80%'), findsOneWidget);
    expect(find.textContaining('150/87.5'), findsOneWidget);
    expect(find.textContaining('صائم: '), findsOneWidget);
    expect(find.textContaining('-2.5'), findsWidgets);
    expect(find.text('Metformin'), findsOneWidget);
    expect(find.textContaining('متأخرة: 3'), findsOneWidget);
    expect(find.textContaining('ليس تشخيصًا'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('writes the smart summary on request and says who wrote it', (tester) async {
    await signInAs('patient');
    final month = _thisMonth();
    final server = FakeServer()
      ..on('GET', '/health-report', json: _full(month))
      ..on('POST', '/health-report/summary', json: {'summary': 'شهر جيد بشكل عام.', 'ai': true});
    await pumpScreen(tester, const HealthReportScreen());
    await _tap(tester, find.text('اكتب الملخص الذكي'));
    expect(find.text('شهر جيد بشكل عام.'), findsOneWidget);
    expect(find.text('كتبه الذكاء الاصطناعي'), findsOneWidget);
    expect(server.jsonOf(server.calls('POST', '/health-report/summary').single), {'month': month, 'language': 'ar'});
  });

  testWidgets('the summary from the numbers is labelled as such', (tester) async {
    await signInAs('patient');
    FakeServer()
      ..on('GET', '/health-report', json: _full(_thisMonth()))
      ..on('POST', '/health-report/summary', json: {'summary': 'ملخص.', 'ai': false});
    await pumpScreen(tester, const HealthReportScreen());
    await _tap(tester, find.text('اكتب الملخص الذكي'));
    expect(find.text('ملخص من الأرقام'), findsOneWidget);
  });

  testWidgets('moves to the previous month but not past this one', (tester) async {
    await signInAs('patient');
    final now = DateTime.now();
    final previous = DateTime(now.year, now.month - 1);
    final prev = '${previous.year}-${previous.month.toString().padLeft(2, '0')}';
    final server = FakeServer()
      ..on('GET', '/health-report', builder: (request) => _empty(request.url.queryParameters['month']!));
    await pumpScreen(tester, const HealthReportScreen());
    IconButton button(String tooltip) =>
        tester.widget<IconButton>(find.ancestor(of: find.byTooltip(tooltip), matching: find.byType(IconButton)).first);
    expect(button('الشهر التالي').onPressed, isNull);
    expect(button('الشهر السابق').onPressed, isNotNull);
    await _tap(tester, find.byTooltip('الشهر السابق'));
    expect(server.calls('GET', '/health-report').last.url.queryParameters['month'], prev);
    expect(find.text('الشهر جارٍ: حتى اليوم'), findsNothing);
    expect(button('الشهر التالي').onPressed, isNotNull);
  });

  testWidgets('copies the report as text', (tester) async {
    await signInAs('patient');
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    FakeServer().on('GET', '/health-report', json: _full(_thisMonth()));
    await pumpScreen(tester, const HealthReportScreen());
    await _tap(tester, find.text('نسخ التقرير'));
    expect(copied, contains('تقريري الصحي'));
    expect(copied, contains('Metformin: 20% (2/10)'));
    expect(copied, contains('ليس تشخيصًا'));
  });

  testWidgets('fits a phone', (tester) async {
    await signInAs('patient');
    FakeServer().on('GET', '/health-report', json: _full(_thisMonth()));
    await pumpScreen(tester, const HealthReportScreen(), size: const Size(390, 844));
    expect(tester.takeException(), isNull);
  });
}
