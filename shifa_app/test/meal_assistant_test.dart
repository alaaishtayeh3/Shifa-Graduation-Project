import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/meal_analysis.dart';
import 'package:shifa_app/screens/patient/meal_assistant_screen.dart';
import 'package:shifa_app/services/file_choice.dart';

import 'support/test_support.dart';

// A real 1x1 PNG, so the preview can be drawn.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

Map<String, dynamic> _analysis({
  bool isFood = true,
  List<String> notes = const [],
}) => {
  'isFood': isFood,
  'title': isFood ? 'صحن حمص مع خبز' : 'قطة',
  'dishes': isFood
      ? [
          {'name': 'حمص بالطحينة', 'portion': 'صحن صغير'},
          {'name': 'خبز عربي', 'portion': null},
        ]
      : [],
  'calories': {'min': isFood ? 420 : 0, 'max': isFood ? 560 : 0},
  'nutrients': {'protein': 15, 'carbs': 55, 'fat': 20, 'fiber': 9},
  'benefits': isFood ? ['الحمص غني بالألياف والبروتين النباتي.'] : [],
  'cautions': isFood ? ['الخبز الأبيض يرفع السكر بسرعة.'] : [],
  'conditionNotes': notes,
  'tips': isFood ? ['أضف خضارًا طازجة بجانب الطبق.'] : [],
  'confidence': 'medium',
};

FakeServer _server({
  String mealProvider = 'gemini',
  Object? reply,
  int status = 200,
}) => FakeServer()
  ..on(
    'GET',
    '/health-assistant/status',
    json: {
      'provider': 'gemini',
      'mealProvider': mealProvider,
      'dailyLimit': 40,
      'maxMessageLength': 1500,
    },
  )
  ..on(
    'POST',
    '/health-assistant/meal',
    status: status,
    json: reply ?? {'analysis': _analysis(), 'demo': false, 'refused': false},
  );

void _pickPhoto() {
  final original = FileChoice.pick;
  FileChoice.pick = ({required bool allowPdf}) async =>
      ChosenFile(name: 'meal.png', bytes: _png);
  addTearDown(() => FileChoice.pick = original);
}

Future<void> _chooseAndAnalyse(WidgetTester tester) async {
  await tester.tap(find.text('اختر صورة'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('حلّل الوجبة'));
  await tester.pumpAndSettle();
}

void main() {
  test('the model reads the server answer and drops empty items', () {
    final reply = MealReply.fromJson({
      'analysis': {
        ..._analysis(),
        'benefits': ['a', '', 3],
        'dishes': [
          {'name': ''},
          {'name': 'فلافل'},
        ],
      },
      'demo': true,
    });
    final a = reply.analysis!;
    expect(reply.demo, isTrue);
    expect(a.caloriesMin, 420);
    expect(a.caloriesMax, 560);
    expect(a.benefits, ['a']);
    expect(a.dishes.single.name, 'فلافل');
    expect(
      MealReply.fromJson({'analysis': null, 'refused': true}).analysis,
      isNull,
    );
  });

  testWidgets('a visitor is asked to sign in', (tester) async {
    signedOut();
    _server();
    await pumpScreen(tester, const MealAssistantScreen());
    expect(find.text('اختر صورة'), findsNothing);
  });

  testWidgets('the analyse button waits for a photo', (tester) async {
    signInAs('patient');
    _server();
    await pumpScreen(tester, const MealAssistantScreen());
    final button = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('حلّل الوجبة'),
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      ),
    );
    expect(button.onPressed, isNull);
    expect(find.text('النتيجة تظهر هنا'), findsOneWidget);
    expect(find.textContaining('الصورة لا تُحفظ'), findsOneWidget);
    // Not in demo mode, so no demo notice.
    expect(find.textContaining('نسخة تجريبية'), findsNothing);
  });

  testWidgets(
    'sends the photo with the chosen conditions and the note, and shows the result',
    (tester) async {
      signInAs('patient');
      final server = _server(
        reply: {
          'analysis': _analysis(notes: ['قلّل كمية الخبز.']),
          'demo': false,
          'refused': false,
        },
      );
      _pickPhoto();
      await pumpScreen(tester, const MealAssistantScreen());

      await tester.tap(find.text('اختر صورة'));
      await tester.pumpAndSettle();
      expect(find.text('تغيير الصورة'), findsOneWidget);
      await tester.tap(find.text('سكري'));
      await tester.tap(find.text('ضغط مرتفع'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'صحن كامل');
      await tester.tap(find.text('حلّل الوجبة'));
      await tester.pumpAndSettle();

      final upload = server.calls('POST', '/health-assistant/meal').single;
      expect(upload.headers['content-type'], startsWith('multipart/form-data'));
      final body = utf8.decode(upload.bodyBytes, allowMalformed: true);
      expect(body, contains('name="photo"; filename="meal.png"'));
      expect(body, contains('image/png'));
      expect(body, contains('diabetes,hypertension'));
      expect(body, contains('صحن كامل'));
      expect(body, contains('name="language"'));

      expect(find.text('صحن حمص مع خبز'), findsOneWidget);
      expect(find.textContaining('420'), findsOneWidget);
      expect(find.text('15 غ'), findsOneWidget);
      expect(
        find.textContaining('حمص بالطحينة', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('الحمص غني بالألياف والبروتين النباتي.'),
        findsOneWidget,
      );
      expect(find.text('ملاحظات لحالتك'), findsOneWidget);
      expect(find.text('قلّل كمية الخبز.'), findsOneWidget);
      expect(find.text('دقة التقدير: متوسطة'), findsOneWidget);
    },
  );

  testWidgets(
    'no conditions chosen means no condition field and no notes heading',
    (tester) async {
      signInAs('patient');
      final server = _server();
      _pickPhoto();
      await pumpScreen(
        tester,
        const MealAssistantScreen(),
        size: const Size(390, 2400),
      );
      await _chooseAndAnalyse(tester);
      final body = utf8.decode(
        server.calls('POST', '/health-assistant/meal').single.bodyBytes,
        allowMalformed: true,
      );
      expect(body, isNot(contains('name="conditions"')));
      expect(find.text('ملاحظات لحالتك'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a photo with no food says so', (tester) async {
    signInAs('patient');
    _server(
      reply: {
        'analysis': _analysis(isFood: false),
        'demo': false,
        'refused': false,
      },
    );
    _pickPhoto();
    await pumpScreen(tester, const MealAssistantScreen());
    await _chooseAndAnalyse(tester);
    expect(find.text('لا تظهر وجبة في الصورة'), findsOneWidget);
  });

  testWidgets('a refused photo asks for another one', (tester) async {
    signInAs('patient');
    _server(reply: {'analysis': null, 'demo': false, 'refused': true});
    _pickPhoto();
    await pumpScreen(tester, const MealAssistantScreen());
    await _chooseAndAnalyse(tester);
    expect(find.text('تعذّر تحليل هذه الصورة'), findsOneWidget);
  });

  testWidgets('a server error is shown with a retry button', (tester) async {
    signInAs('patient');
    _server(status: 429, reply: {'error': 'لقد وصلت إلى الحد اليومي.'});
    _pickPhoto();
    await pumpScreen(tester, const MealAssistantScreen());
    await _chooseAndAnalyse(tester);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
  });

  testWidgets('demo mode is announced and the result is marked', (
    tester,
  ) async {
    signInAs('patient');
    _server(
      mealProvider: 'demo',
      reply: {'analysis': _analysis(), 'demo': true, 'refused': false},
    );
    _pickPhoto();
    await pumpScreen(tester, const MealAssistantScreen(), language: 'en');
    expect(find.textContaining('Demo version'), findsOneWidget);
    await tester.tap(find.text('Choose a photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Analyse the meal'));
    await tester.pumpAndSettle();
    expect(find.text('Demo result'), findsOneWidget);
    expect(find.text('15 g'), findsOneWidget);
  });
}
