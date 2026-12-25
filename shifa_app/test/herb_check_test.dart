import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/screens/patient/interaction_check_screen.dart';

import 'support/test_support.dart';

const _herbs = [
  {'id': 'ginkgo', 'ar': 'الجنكة', 'en': 'Ginkgo'},
  {'id': 'ginger', 'ar': 'الزنجبيل', 'en': 'Ginger'},
];

Map<String, dynamic> _result({String? explanation, String? note, bool withExplanation = false}) => {
  'medicine': {'name': 'warfarin', 'searchedAs': 'warfarin'},
  'searchedSections': ['Boxed warning', 'Drug interactions'],
  'results': [
    {
      'herb': _herbs[0],
      'mentioned': true,
      'mentions': [
        {'section': 'Drug interactions', 'text': 'Some botanicals may cause bleeding events (e.g., garlic and Ginkgo biloba).'},
      ],
    },
    {'herb': _herbs[1], 'mentioned': false, 'mentions': []},
  ],
  'general': [
    {'section': 'Drug interactions', 'text': 'Exercise caution when botanical (herbal) products are taken.'},
  ],
  if (withExplanation) 'explanation': explanation,
  'explanationNote': ?note,
};

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<FakeServer> _open(WidgetTester tester, {Map<String, dynamic>? explained}) async {
  await signInAs('patient');
  final server = FakeServer()
    ..on('GET', '/assistant/herbs', json: _herbs)
    ..on('GET', '/medicines', json: [])
    ..on('POST', '/assistant/herbs', builder: (request) {
      final body = request.body.contains('"explain":true');
      return body && explained != null ? explained : _result();
    });
  await pumpScreen(tester, const InteractionCheckScreen());
  await _tap(tester, find.text('دواء مع أعشاب'));
  return server;
}

void main() {
  testWidgets('finds the herb the label names and is careful about the others', (tester) async {
    final server = await _open(tester);
    await tester.enterText(find.byKey(const ValueKey('herb-medicine')), 'warfarin');
    await _tap(tester, find.text('الجنكة'));
    await _tap(tester, find.text('الزنجبيل'));
    await _tap(tester, find.text('افحص مع الأعشاب'));
    final sent = server.jsonOf(server.calls('POST', '/assistant/herbs').single);
    expect(sent['name'], 'warfarin');
    expect(sent['herbs'], unorderedEquals(['ginkgo', 'ginger']));
    expect(sent['explain'], false);
    expect(find.textContaining('النشرة تذكر الجنكة'), findsOneWidget);
    expect(find.textContaining('Ginkgo biloba'), findsOneWidget);
    expect(find.textContaining('لم تذكرها النشرة: الزنجبيل'), findsOneWidget);
    expect(find.textContaining('لا يعني أن الجمع آمن'), findsOneWidget);
    expect(find.textContaining('المنتجات العشبية عمومًا'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('asks for a medicine and a herb first', (tester) async {
    final server = await _open(tester);
    await _tap(tester, find.text('افحص مع الأعشاب'));
    expect(find.text('اختر الدواء وعشبة واحدة على الأقل.'), findsOneWidget);
    expect(server.calls('POST', '/assistant/herbs'), isEmpty);
  });

  testWidgets('explains the found sentences on request', (tester) async {
    await _open(tester, explained: _result(withExplanation: true, explanation: '- الجنكة قد تزيد خطر النزيف مع الوارفارين.'));
    await tester.enterText(find.byKey(const ValueKey('herb-medicine')), 'warfarin');
    await _tap(tester, find.text('الجنكة'));
    await _tap(tester, find.text('افحص مع الأعشاب'));
    await _tap(tester, find.text('اشرحها لي ببساطة'));
    expect(find.text('شرح المساعد الذكي'), findsOneWidget);
    expect(find.textContaining('قد تزيد خطر النزيف'), findsOneWidget);
  });

  testWidgets('says so when the AI assistant is not set up', (tester) async {
    await _open(tester, explained: _result(withExplanation: true, note: 'The AI assistant is not set up, so only the label sentences are shown.'));
    await tester.enterText(find.byKey(const ValueKey('herb-medicine')), 'warfarin');
    await _tap(tester, find.text('الجنكة'));
    await _tap(tester, find.text('افحص مع الأعشاب'));
    await _tap(tester, find.text('اشرحها لي ببساطة'));
    expect(find.textContaining('not set up'), findsOneWidget);
    expect(find.text('اشرحها لي ببساطة'), findsNothing);
  });
}
