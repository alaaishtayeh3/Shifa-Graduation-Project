import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/road_checkpoint.dart';
import 'package:shifa_app/screens/patient/checkpoints_screen.dart';

import 'support/test_support.dart';

Map<String, dynamic> _row(
  String id,
  String name,
  String city, {
  Map<String, dynamic>? entering,
  Map<String, dynamic>? leaving,
}) => {
  'id': id,
  'name': name,
  'city': city,
  'entering': {'status': entering, 'updatedAt': '2026-12-22T18:28:32'},
  'leaving': {'status': leaving, 'updatedAt': '2026-12-22T17:05:00'},
};

Map<String, dynamic> _board({
  bool configured = true,
  bool stale = false,
  List<Map<String, dynamic>>? rows,
}) => {
  'configured': configured,
  'stale': stale,
  'source': {
    'name': {'ar': 'تطبيق رايح وين؟', 'en': 'Aween Rayeh'},
    'url': 'https://aweenrayeh.com',
  },
  'generatedAt': '2026-12-22T18:30:00Z',
  'fetchedAt': '2026-12-22T18:30:05Z',
  'checkpoints':
      rows ??
      [
        _row('1', 'حوارة', 'نابلس'),
        _row('2', 'بيت إيبا', 'نابلس'),
        _row('3', 'عطارة', 'رام الله'),
      ],
};

void _serve(Map<String, dynamic> json) {
  FakeServer().on('GET', '/roads/checkpoints', json: json);
}

void main() {
  group('the model', () {
    test('reads checkpoints, cities and statuses', () {
      final board = CheckpointBoard.fromJson(
        _board(
          rows: [
            _row(
              '1',
              'حوارة',
              'نابلس',
              entering: {'state': 'open', 'text': 'سالك'},
            ),
            _row(
              '2',
              'عطارة',
              'رام الله',
              leaving: {'state': 'closed', 'text': 'مغلق'},
            ),
            {'id': '', 'name': 'بلا رقم'},
          ],
        ),
      );
      expect(board.configured, isTrue);
      expect(board.checkpoints, hasLength(2));
      expect(board.cities, ['نابلس', 'رام الله']);
      expect(board.anyStatus, isTrue);
      expect(board.checkpoints.first.entering.state, CheckpointState.open);
      expect(board.checkpoints.first.leaving.hasStatus, isFalse);
      expect(board.checkpoints.last.leaving.text, 'مغلق');
    });

    test('shows times without a zone as written, inside an isolate', () {
      expect(
        checkpointTime('2026-12-22T18:28:32'),
        contains('2026-12-22 18:28'),
      );
      expect(checkpointTime(null), '');
      expect(checkpointTime('أمس'), contains('أمس'));
    });
  });

  group('the page', () {
    testWidgets('says the source is not connected yet', (tester) async {
      signedOut();
      _serve(_board(configured: false, rows: const []));
      await pumpScreen(tester, const CheckpointsScreen());
      expect(find.text('تحديثات الحواجز غير مفعّلة بعد'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('lists checkpoints by city with their last change', (
      tester,
    ) async {
      signedOut();
      _serve(_board());
      await pumpScreen(tester, const CheckpointsScreen());
      expect(find.text('حوارة'), findsOneWidget);
      expect(find.text('عطارة'), findsOneWidget);
      // City headings plus the city chips.
      expect(find.text('نابلس'), findsNWidgets(2));
      expect(find.textContaining('آخر تغيير'), findsNWidgets(6));
      // No statuses in the data, so the page explains what the times mean.
      expect(find.textContaining('وليس الحالة نفسها'), findsOneWidget);
      expect(find.textContaining('المصدر: تطبيق رايح وين؟'), findsOneWidget);
    });

    testWidgets('shows a status chip when the source gives one', (
      tester,
    ) async {
      signedOut();
      _serve(
        _board(
          rows: [
            _row(
              '1',
              'حوارة',
              'نابلس',
              entering: {'state': 'open', 'text': 'سالك'},
              leaving: {'state': 'congested', 'text': 'أزمة'},
            ),
          ],
        ),
      );
      await pumpScreen(tester, const CheckpointsScreen());
      expect(find.text('سالك'), findsOneWidget);
      expect(find.text('أزمة'), findsOneWidget);
      expect(find.textContaining('وليس الحالة نفسها'), findsNothing);
    });

    testWidgets('warns when the copy is old', (tester) async {
      signedOut();
      _serve(_board(stale: true));
      await pumpScreen(tester, const CheckpointsScreen());
      expect(find.textContaining('تعذّر تحديث البيانات الآن'), findsOneWidget);
    });

    testWidgets('search and the city chips filter the list', (tester) async {
      signedOut();
      _serve(_board());
      await pumpScreen(tester, const CheckpointsScreen());

      await tester.enterText(find.byType(TextField), 'عطا');
      await tester.pumpAndSettle();
      expect(find.text('عطارة'), findsOneWidget);
      expect(find.text('حوارة'), findsNothing);

      await tester.enterText(find.byType(TextField), 'لا يوجد');
      await tester.pumpAndSettle();
      expect(find.text('لا يوجد حاجز بهذا الاسم'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '');
      await tester.tap(find.widgetWithText(ChoiceChip, 'رام الله'));
      await tester.pumpAndSettle();
      expect(find.text('عطارة'), findsOneWidget);
      expect(find.text('حوارة'), findsNothing);
    });

    testWidgets('fits a phone in English', (tester) async {
      signedOut();
      _serve(_board());
      await pumpScreen(
        tester,
        const CheckpointsScreen(),
        size: const Size(360, 1600),
        language: 'en',
      );
      expect(find.text('Checkpoints'), findsWidgets);
      expect(find.text('Entering'), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    });
  });
}
