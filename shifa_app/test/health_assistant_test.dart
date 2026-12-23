import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/health_chat.dart';
import 'package:shifa_app/screens/patient/health_assistant_screen.dart';

import 'support/test_support.dart';

Map<String, dynamic> _reply(
  String text, {
  bool emergency = false,
  bool demo = false,
}) => {'reply': text, 'emergency': emergency, 'demo': demo, 'refused': false};

FakeServer _server({String provider = 'claude'}) {
  final server = FakeServer()
    ..on(
      'GET',
      '/health-assistant/status',
      json: {'provider': provider, 'dailyLimit': 40, 'maxMessageLength': 1500},
    )
    ..on(
      'POST',
      '/health-assistant/chat',
      json: _reply('الزنجبيل قد يخفف أعراض الزكام الخفيفة.'),
    );
  return server;
}

void main() {
  group('the models', () {
    test('a reply becomes an assistant turn and keeps its flags', () {
      final turn = HealthChatReply.fromJson(
        _reply('مرحبا', emergency: true, demo: true),
      ).toTurn();
      expect(turn.fromUser, isFalse);
      expect(turn.text, 'مرحبا');
      expect(turn.emergency, isTrue);
      expect(turn.demo, isTrue);
    });

    test('the status says whether the real model is connected', () {
      expect(
        HealthAssistantStatus.fromJson({'provider': 'demo'}).isDemo,
        isTrue,
      );
      expect(
        HealthAssistantStatus.fromJson({'provider': 'claude'}).isDemo,
        isFalse,
      );
      expect(
        HealthAssistantStatus.fromJson({'provider': 'gemini'}).isDemo,
        isFalse,
      );
      expect(HealthAssistantStatus.fromJson({}).dailyLimit, 40);
    });
  });

  group('the chat screen', () {
    testWidgets('a visitor is asked to sign in', (tester) async {
      signedOut();
      _server();
      await pumpScreen(tester, const HealthAssistantScreen());
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('shows the safety notice and the suggested questions', (
      tester,
    ) async {
      signInAs('patient');
      _server();
      await pumpScreen(
        tester,
        const HealthAssistantScreen(),
        size: const Size(900, 1400),
      );
      expect(
        find.textContaining('لا تغني عن الطبيب أو الصيدلي'),
        findsOneWidget,
      );
      expect(find.text('هل ينفع الزنجبيل مع الزكام؟'), findsOneWidget);
      expect(find.textContaining('نسخة تجريبية'), findsNothing);
    });

    testWidgets('says so when the real model is not connected', (tester) async {
      signInAs('patient');
      _server(provider: 'demo');
      await pumpScreen(
        tester,
        const HealthAssistantScreen(),
        size: const Size(900, 1400),
      );
      expect(find.textContaining('نسخة تجريبية'), findsOneWidget);
    });

    testWidgets('tapping a suggestion sends it and shows the reply', (
      tester,
    ) async {
      signInAs('patient');
      final server = _server();
      await pumpScreen(
        tester,
        const HealthAssistantScreen(),
        size: const Size(900, 1400),
      );
      await tester.tap(find.text('هل ينفع الزنجبيل مع الزكام؟'));
      await tester.pumpAndSettle();

      final body = server.jsonOf(
        server.calls('POST', '/health-assistant/chat').single,
      ) as Map;
      expect(body['language'], 'ar');
      expect((body['messages'] as List).single, {
        'role': 'user',
        'content': 'هل ينفع الزنجبيل مع الزكام؟',
      });
      expect(
        find.text('الزنجبيل قد يخفف أعراض الزكام الخفيفة.'),
        findsOneWidget,
      );
      // The suggestions go away once the chat has started, and the question stays on screen.
      expect(find.byType(ActionChip), findsNothing);
      expect(find.text('هل ينفع الزنجبيل مع الزكام؟'), findsOneWidget);
    });

    testWidgets(
      'typing a question and pressing send keeps the whole conversation',
      (tester) async {
        signInAs('patient');
        final server = _server();
        await pumpScreen(
          tester,
          const HealthAssistantScreen(),
          size: const Size(900, 1400),
        );
        await tester.enterText(find.byType(TextField), '  عندي زكام  ');
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsOneWidget);
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty,
        );

        await tester.enterText(find.byType(TextField), 'وماذا عن الحرارة؟');
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pumpAndSettle();

        final second = server.jsonOf(
          server.calls('POST', '/health-assistant/chat').last,
        ) as Map;
        final messages = (second['messages'] as List).cast<Map>();
        expect(messages.map((m) => m['role']), ['user', 'assistant', 'user']);
        expect(messages.first['content'], 'عندي زكام');
      },
    );

    testWidgets('an empty message is not sent', (tester) async {
      signInAs('patient');
      final server = _server();
      await pumpScreen(
        tester,
        const HealthAssistantScreen(),
        size: const Size(900, 1400),
      );
      await tester.enterText(find.byType(TextField), '   ');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();
      expect(server.calls('POST', '/health-assistant/chat'), isEmpty);
    });

    testWidgets('an emergency reply is marked as one', (tester) async {
      signInAs('patient');
      final server = _server();
      server.on(
        'POST',
        '/health-assistant/chat',
        json: _reply('اتصل بالإسعاف على 101.', emergency: true),
      );
      await pumpScreen(
        tester,
        const HealthAssistantScreen(),
        size: const Size(900, 1400),
      );
      await tester.enterText(find.byType(TextField), 'عندي ألم في الصدر');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();
      expect(find.text('حالة طارئة محتملة'), findsOneWidget);
      expect(find.text('اتصل بالإسعاف على 101.'), findsOneWidget);
    });

    testWidgets('a demo reply is labelled', (tester) async {
      signInAs('patient');
      final server = _server(provider: 'demo');
      server.on(
        'POST',
        '/health-assistant/chat',
        json: _reply('هذا رد تجريبي.', demo: true),
      );
      await pumpScreen(
        tester,
        const HealthAssistantScreen(),
        size: const Size(900, 1400),
      );
      await tester.enterText(find.byType(TextField), 'صداع');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();
      expect(find.text('رد تجريبي'), findsOneWidget);
    });

    testWidgets(
      'a failure shows the message and "try again" repeats the question',
      (tester) async {
        signInAs('patient');
        final server = _server();
        server.on(
          'POST',
          '/health-assistant/chat',
          status: 503,
          json: {'error': 'The assistant is not available right now'},
        );
        await pumpScreen(
          tester,
          const HealthAssistantScreen(),
          size: const Size(900, 1400),
        );
        await tester.enterText(find.byType(TextField), 'صداع');
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pumpAndSettle();
        expect(find.text('إعادة المحاولة'), findsOneWidget);

        server.on(
          'POST',
          '/health-assistant/chat',
          json: _reply('اشرب ماءً وارتح.'),
        );
        await tester.tap(find.text('إعادة المحاولة'));
        await tester.pumpAndSettle();
        expect(find.text('اشرب ماءً وارتح.'), findsOneWidget);
        expect(find.text('إعادة المحاولة'), findsNothing);
        expect(server.calls('POST', '/health-assistant/chat').length, 2);
        // The question was not added twice.
        expect(find.text('صداع'), findsOneWidget);
      },
    );

    testWidgets('"new chat" clears the conversation', (tester) async {
      signInAs('patient');
      _server();
      await pumpScreen(
        tester,
        const HealthAssistantScreen(),
        size: const Size(900, 1400),
      );
      await tester.tap(find.text('هل ينفع الزنجبيل مع الزكام؟'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('محادثة جديدة'));
      await tester.pumpAndSettle();
      expect(find.byType(ActionChip), findsWidgets);
      expect(find.text('الزنجبيل قد يخفف أعراض الزكام الخفيفة.'), findsNothing);
    });

    testWidgets('works in English and asks the server for English', (
      tester,
    ) async {
      signInAs('patient');
      final server = _server();
      await pumpScreen(
        tester,
        const HealthAssistantScreen(),
        size: const Size(900, 1400),
        language: 'en',
      );
      expect(find.text('Health assistant'), findsWidgets);
      await tester.tap(find.text('Does ginger help with a cold?'));
      await tester.pumpAndSettle();
      final body = server.jsonOf(
        server.calls('POST', '/health-assistant/chat').single,
      ) as Map;
      expect(body['language'], 'en');
    });

    testWidgets('fits a phone without overflow', (tester) async {
      signInAs('patient');
      _server(provider: 'demo');
      await pumpScreen(
        tester,
        const HealthAssistantScreen(),
        size: const Size(390, 900),
      );
      await tester.tap(find.text('هل ينفع الزنجبيل مع الزكام؟'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
