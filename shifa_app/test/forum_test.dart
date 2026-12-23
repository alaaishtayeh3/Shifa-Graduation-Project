import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/forum.dart';
import 'package:shifa_app/screens/patient/forum_post_screen.dart';
import 'package:shifa_app/screens/patient/forum_screen.dart';
import 'package:shifa_app/screens/platform_admin/forum_page.dart';

import 'support/test_support.dart';

Map<String, dynamic> _post({
  int id = 7,
  String title = 'شرب الماء بكميات كافية',
  String status = 'published',
  String? videoUrl,
  bool liked = false,
  bool mine = false,
  bool verified = false,
  String? note,
}) => {
  'id': id,
  'title': title,
  'body': 'شرب الماء بانتظام خلال اليوم يساعد على تخفيف الصداع والتعب.',
  'category': 'tips',
  'videoUrl': videoUrl,
  'status': status,
  'reviewNote': note,
  'createdAt': '2026-12-10T10:00:00.000Z',
  'author': {'name': 'سارة', 'verified': verified},
  'likeCount': 3,
  'commentCount': 2,
  'likedByMe': liked,
  'mine': mine,
};

Map<String, dynamic> _comment({int id = 1, int userId = 9, String body = 'معلومة مفيدة'}) => {
  'id': id,
  'body': body,
  'userId': userId,
  'createdAt': '2026-12-11T10:00:00.000Z',
  'author': {'name': 'ليث', 'verified': false},
};

void main() {
  group('feed', () {
    testWidgets('a visitor can read posts and sees the safety notice', (tester) async {
      signedOut();
      FakeServer().on('GET', '/forum/posts', json: {'posts': [_post()], 'hasMore': false});
      await pumpScreen(tester, const ForumScreen());
      expect(find.text('شرب الماء بكميات كافية'), findsOneWidget);
      expect(find.textContaining('وليست بديلًا عن استشارة الطبيب أو الصيدلي'), findsOneWidget);
      expect(find.text('منشوراتي'), findsNothing);
    });

    testWidgets('shows the verified badge and the counts', (tester) async {
      signedOut();
      FakeServer().on('GET', '/forum/posts', json: {'posts': [_post(verified: true)], 'hasMore': false});
      await pumpScreen(tester, const ForumScreen());
      expect(find.text('صيدلية / إدارة'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('an empty forum invites the first post', (tester) async {
      signedOut();
      FakeServer().on('GET', '/forum/posts', json: {'posts': [], 'hasMore': false});
      await pumpScreen(tester, const ForumScreen());
      expect(find.text('لا توجد منشورات بعد'), findsOneWidget);
    });

    testWidgets('a topic filter reloads the feed with that topic', (tester) async {
      signedOut();
      final server = FakeServer()..on('GET', '/forum/posts', json: {'posts': [_post()], 'hasMore': false});
      await pumpScreen(tester, const ForumScreen());
      await tester.tap(find.widgetWithText(ChoiceChip, 'التغذية'));
      await tester.pumpAndSettle();
      final calls = server.calls('GET', '/forum/posts');
      expect(calls.last.url.queryParameters['category'], 'nutrition');
    });

    testWidgets('"show more" asks for posts before the last one', (tester) async {
      signedOut();
      final server = FakeServer()..on('GET', '/forum/posts', json: {'posts': [_post(id: 7), _post(id: 5, title: 'منشور أقدم')], 'hasMore': true});
      await pumpScreen(tester, const ForumScreen());
      await tester.tap(find.text('عرض المزيد'));
      await tester.pumpAndSettle();
      expect(server.calls('GET', '/forum/posts').last.url.queryParameters['before'], '5');
    });

    testWidgets('a failed load can be retried', (tester) async {
      signedOut();
      FakeServer().on('GET', '/forum/posts', status: 500, json: {'error': 'boom'});
      await pumpScreen(tester, const ForumScreen());
      expect(find.byIcon(Icons.refresh_rounded), findsWidgets);
    });

    testWidgets('"my posts" shows the state of each post and the reason for a rejection', (tester) async {
      await signInAs('patient');
      FakeServer()
        ..on('GET', '/forum/posts', json: {'posts': [], 'hasMore': false})
        ..on('GET', '/forum/my-posts', json: [
          _post(id: 1, title: 'ينتظر', status: 'pending', mine: true),
          _post(id: 2, title: 'مرفوض', status: 'rejected', mine: true, note: 'ادعاء غير مثبت'),
        ]);
      await pumpScreen(tester, const ForumScreen());
      await tester.tap(find.widgetWithText(ChoiceChip, 'منشوراتي'));
      await tester.pumpAndSettle();
      expect(find.text('بانتظار المراجعة'), findsOneWidget);
      expect(find.textContaining('ادعاء غير مثبت'), findsOneWidget);
    });
  });

  group('new post', () {
    testWidgets('sends the form with its topic and tells a patient it awaits review', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/forum/posts', json: {'posts': [], 'hasMore': false})
        ..on('GET', '/forum/my-posts', json: [])
        ..on('POST', '/forum/posts', status: 201, json: {'id': 9, 'status': 'pending'});
      await pumpScreen(tester, const ForumScreen());
      await tester.tap(find.widgetWithText(FilledButton, 'منشور جديد').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'فوائد المشي اليومي');
      await tester.enterText(find.byType(TextFormField).at(1), 'المشي نصف ساعة يوميًا يفيد القلب والمزاج.');
      await tester.enterText(find.byType(TextFormField).at(2), 'https://youtu.be/dQw4w9WgXcQ');
      await tester.tap(find.widgetWithText(ChoiceChip, 'التغذية').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'نشر'));
      await tester.pumpAndSettle();
      final sent = server.jsonOf(server.calls('POST', '/forum/posts').single);
      expect(sent['category'], 'nutrition');
      expect(sent['videoUrl'], 'https://youtu.be/dQw4w9WgXcQ');
      expect(find.textContaining('وسيظهر بعد الموافقة'), findsOneWidget);
    });

    testWidgets('a short text or a link that is not YouTube is refused before sending', (tester) async {
      await signInAs('patient');
      final server = FakeServer()..on('GET', '/forum/posts', json: {'posts': [], 'hasMore': false});
      await pumpScreen(tester, const ForumScreen());
      await tester.tap(find.widgetWithText(FilledButton, 'منشور جديد').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'عنوان جيد');
      await tester.enterText(find.byType(TextFormField).at(1), 'قصير');
      await tester.enterText(find.byType(TextFormField).at(2), 'https://example.com/video');
      await tester.tap(find.widgetWithText(FilledButton, 'نشر'));
      await tester.pumpAndSettle();
      expect(find.textContaining('النص قصير جدًا'), findsOneWidget);
      expect(find.textContaining('أدخل رابط يوتيوب'), findsOneWidget);
      expect(server.calls('POST', '/forum/posts'), isEmpty);
    });
  });

  group('post', () {
    Future<FakeServer> open(
      WidgetTester tester, {
      Map<String, dynamic>? post,
      List<Map<String, dynamic>> comments = const [],
      String role = 'patient',
    }) async {
      await signInAs(role);
      final server = FakeServer()
        ..on('GET', '/forum/posts/7', json: post ?? _post())
        ..on('GET', '/forum/posts/7/comments', json: comments)
        ..on('POST', '/forum/posts/7/like', json: {'liked': true, 'likeCount': 4})
        ..on('POST', '/forum/posts/7/comments', status: 201, json: {'id': 3})
        ..on('POST', '/forum/posts/7/report', status: 201, json: {'reported': true})
        ..on('POST', '/forum/comments/1/report', status: 201, json: {'reported': true})
        ..on('DELETE', '/forum/comments/1', status: 204)
        ..on('DELETE', '/forum/posts/7', status: 204);
      await pumpScreen(tester, const ForumPostScreen(postId: 7));
      return server;
    }

    testWidgets('shows the post, its video card and the comments', (tester) async {
      await open(tester, post: _post(videoUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ'), comments: [_comment()]);
      expect(find.text('شرب الماء بكميات كافية'), findsOneWidget);
      expect(find.text('شاهد الفيديو على يوتيوب'), findsOneWidget);
      expect(find.text('معلومة مفيدة'), findsOneWidget);
    });

    testWidgets('liking sends the request and reloads the post', (tester) async {
      final server = await open(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, '3'));
      await tester.pumpAndSettle();
      expect(server.calls('POST', '/forum/posts/7/like'), hasLength(1));
      expect(server.calls('GET', '/forum/posts/7'), hasLength(2));
    });

    testWidgets('a comment is sent and the box is cleared', (tester) async {
      final server = await open(tester);
      await tester.enterText(find.byType(TextField).last, 'شكرًا على المعلومة');
      await tester.tap(find.byTooltip('إرسال'));
      await tester.pumpAndSettle();
      expect(server.jsonOf(server.calls('POST', '/forum/posts/7/comments').single), {'body': 'شكرًا على المعلومة'});
      expect(tester.widget<TextField>(find.byType(TextField).last).controller!.text, isEmpty);
    });

    testWidgets('reporting asks for a reason and sends it', (tester) async {
      final server = await open(tester);
      await tester.tap(find.widgetWithText(TextButton, 'إبلاغ'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'معلومة مضللة');
      await tester.tap(find.widgetWithText(FilledButton, 'إرسال البلاغ'));
      await tester.pumpAndSettle();
      expect(server.jsonOf(server.calls('POST', '/forum/posts/7/report').single), {'reason': 'معلومة مضللة'});
      expect(find.text('وصلنا بلاغك، شكرًا لك.'), findsOneWidget);
    });

    testWidgets('only the author sees "delete" on a post, and only the author on a comment', (tester) async {
      await open(tester, comments: [_comment(userId: 9)]);
      expect(find.widgetWithText(TextButton, 'حذف'), findsNothing);
      expect(find.byTooltip('حذف التعليق'), findsNothing);
    });

    testWidgets('the author can delete their post', (tester) async {
      final server = await open(tester, post: _post(mine: true));
      await tester.tap(find.widgetWithText(TextButton, 'حذف'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'حذف'));
      await tester.pumpAndSettle();
      expect(server.calls('DELETE', '/forum/posts/7'), hasLength(1));
    });

    testWidgets('a reader sees delete on their own comment (user 1) but not on others', (tester) async {
      await open(tester, comments: [_comment(id: 1, userId: 1), _comment(id: 2, userId: 9)]);
      expect(find.byTooltip('حذف التعليق'), findsOneWidget);
    });

    testWidgets('a pending post shows its state and offers no like or report', (tester) async {
      await open(tester, post: _post(status: 'pending', mine: true));
      expect(find.text('بانتظار المراجعة'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'إبلاغ'), findsNothing);
    });

    testWidgets('fits a phone in both languages', (tester) async {
      for (final language in ['ar', 'en']) {
        await signInAs('patient');
        FakeServer()
          ..on('GET', '/forum/posts/7', json: _post(videoUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ'))
          ..on('GET', '/forum/posts/7/comments', json: [_comment()]);
        await pumpScreen(tester, const ForumPostScreen(postId: 7), size: const Size(390, 844), language: language);
        expect(tester.takeException(), isNull, reason: language);
      }
    });
  });

  group('moderation', () {
    Map<String, dynamic> report({int id = 4, String type = 'post'}) => {
      'id': id,
      'targetType': type,
      'targetId': 7,
      'postId': 7,
      'reason': 'معلومة مضللة',
      'excerpt': 'عنوان المنشور المُبلَّغ عنه',
      'reporterName': 'ليث',
      'createdAt': '2026-12-12T10:00:00.000Z',
    };

    Future<FakeServer> openAdmin(WidgetTester tester, {List<Map<String, dynamic>>? pending, List<Map<String, dynamic>>? reports}) async {
      await signInAs('platform_admin');
      final server = FakeServer()
        ..on('GET', '/forum/admin/pending', json: pending ?? [_post(id: 11, title: 'ينتظر القرار', status: 'pending')])
        ..on('GET', '/forum/admin/reports', json: reports ?? [report()])
        ..on('POST', '/forum/admin/posts/11/approve', json: {'id': 11, 'status': 'published'})
        ..on('POST', '/forum/admin/posts/11/reject', json: {'id': 11, 'status': 'rejected'})
        ..on('POST', '/forum/admin/reports/4/resolve', json: {'resolved': true})
        ..on('DELETE', '/forum/posts/7', status: 204);
      await pumpScreen(tester, const Scaffold(body: SingleChildScrollView(child: AdminForumPage())));
      return server;
    }

    testWidgets('lists the posts waiting and the open reports', (tester) async {
      await openAdmin(tester);
      expect(find.text('ينتظر القرار'), findsOneWidget);
      expect(find.text('عنوان المنشور المُبلَّغ عنه'), findsOneWidget);
      expect(find.textContaining('معلومة مضللة'), findsOneWidget);
    });

    testWidgets('a smart suggestion shows the advice and the rule flags without deciding', (tester) async {
      final server = await openAdmin(tester);
      server.on('POST', '/forum/admin/posts/11/suggest', json: {
        'decision': 'reject',
        'reason': 'يدعو لإيقاف الإنسولين.',
        'concerns': ['التحريض على إيقاف دواء'],
        'flags': [
          {'code': 'stop_medicine', 'level': 'reject'},
        ],
        'ai': true,
      });
      await tester.tap(find.text('اقتراح ذكي'));
      await tester.pumpAndSettle();
      expect(server.jsonOf(server.calls('POST', '/forum/admin/posts/11/suggest').single), {'language': 'ar'});
      expect(find.text('الاقتراح: رفض'), findsOneWidget);
      expect(find.text('بالذكاء الاصطناعي'), findsOneWidget);
      expect(find.text('يدعو لإيقاف الإنسولين.'), findsOneWidget);
      expect(find.text('يدعو لإيقاف دواء'), findsOneWidget);
      expect(find.textContaining('القرار لك'), findsOneWidget);
      expect(find.text('اقتراح ذكي'), findsNothing);
      expect(server.calls('POST', '/forum/admin/posts/11/reject'), isEmpty);
    });

    testWidgets('a suggestion from the rules says the AI is not set up', (tester) async {
      final server = await openAdmin(tester);
      server.on('POST', '/forum/admin/posts/11/suggest', json: {
        'decision': 'approve', 'reason': null, 'concerns': [], 'flags': [], 'ai': false, 'note': 'not_set_up',
      });
      await tester.tap(find.text('اقتراح ذكي'));
      await tester.pumpAndSettle();
      expect(find.text('الاقتراح: موافقة'), findsOneWidget);
      expect(find.text('من القواعد'), findsOneWidget);
      expect(find.textContaining('غير مفعّل'), findsOneWidget);
    });

    testWidgets('approving publishes and reloads the queue', (tester) async {
      final server = await openAdmin(tester);
      await tester.tap(find.text('موافقة ونشر'));
      await tester.pumpAndSettle();
      expect(server.calls('POST', '/forum/admin/posts/11/approve'), hasLength(1));
      expect(server.calls('GET', '/forum/admin/pending'), hasLength(2));
    });

    testWidgets('rejecting needs a reason and sends it', (tester) async {
      final server = await openAdmin(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, 'رفض'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'رفض'));
      await tester.pumpAndSettle();
      expect(server.calls('POST', '/forum/admin/posts/11/reject'), isEmpty);
      await tester.enterText(find.byType(TextFormField).first, 'ادعاء غير مثبت');
      await tester.tap(find.widgetWithText(FilledButton, 'رفض'));
      await tester.pumpAndSettle();
      expect(server.jsonOf(server.calls('POST', '/forum/admin/posts/11/reject').single), {'note': 'ادعاء غير مثبت'});
    });

    testWidgets('dismissing a report closes it without deleting anything', (tester) async {
      final server = await openAdmin(tester);
      await tester.tap(find.text('تجاهل البلاغ'));
      await tester.pumpAndSettle();
      expect(server.calls('POST', '/forum/admin/reports/4/resolve'), hasLength(1));
      expect(server.calls('DELETE', '/forum/posts/7'), isEmpty);
    });

    testWidgets('deleting reported content asks first, then deletes and closes the report', (tester) async {
      final server = await openAdmin(tester);
      await tester.tap(find.text('حذف المحتوى'));
      await tester.pumpAndSettle();
      expect(server.calls('DELETE', '/forum/posts/7'), isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'حذف').last);
      await tester.pumpAndSettle();
      expect(server.calls('DELETE', '/forum/posts/7'), hasLength(1));
      expect(server.calls('POST', '/forum/admin/reports/4/resolve'), hasLength(1));
    });

    testWidgets('empty queues say so', (tester) async {
      await openAdmin(tester, pending: [], reports: []);
      expect(find.text('لا توجد منشورات بانتظار الموافقة.'), findsOneWidget);
      expect(find.text('لا توجد بلاغات مفتوحة.'), findsOneWidget);
    });
  });

  group('model', () {
    test('reads the video id only from a well-formed link', () {
      expect(ForumPost.fromJson(_post(videoUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ')).videoId, 'dQw4w9WgXcQ');
      expect(ForumPost.fromJson(_post(videoUrl: 'https://www.youtube.com/watch?v=bad')).videoId, isNull);
      expect(ForumPost.fromJson(_post()).videoId, isNull);
    });
  });
}
