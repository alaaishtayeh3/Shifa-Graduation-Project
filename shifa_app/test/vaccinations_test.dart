import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/vaccination.dart';
import 'package:shifa_app/screens/patient/vaccinations_screen.dart';

import 'support/test_support.dart';

Map<String, dynamic> _summary({int done = 1, int overdue = 2}) => {
  'total': 17,
  'done': done,
  'overdue': overdue,
  'next': {
    'code': 'penta-1',
    'vaccine': {'ar': 'الخماسي', 'en': 'Pentavalent'},
    'dose': {'ar': 'الجرعة 1', 'en': 'Dose 1'},
    'dueDate': '2026-10-01',
    'status': 'overdue',
  },
};

Map<String, dynamic> _childJson({int id = 1, String name = 'لينا'}) => {
  'id': id,
  'name': name,
  'birthDate': '2026-08-01',
  'sex': 'female',
  'summary': _summary(),
};

Map<String, dynamic> _dose(String code, String ar, String en, int months, String status, {String? givenOn}) => {
  'code': code,
  'vaccine': {'ar': ar, 'en': en},
  'dose': {'ar': 'الجرعة 1', 'en': 'Dose 1'},
  'dueMonths': months,
  'dueDate': '2026-10-01',
  'status': status,
  'givenOn': givenOn,
  'note': null,
};

Map<String, dynamic> _plan({bool official = false}) => {
  'child': _childJson(),
  'source': {'ar': 'جدول مرجعي تقريبي', 'en': 'An approximate reference schedule', 'official': official},
  'summary': _summary(),
  'doses': [
    _dose('bcg', 'السل', 'Tuberculosis', 0, 'done', givenOn: '2026-08-02'),
    _dose('penta-1', 'الخماسي', 'Pentavalent', 2, 'overdue'),
    _dose('polio-1', 'شلل الأطفال', 'Polio', 2, 'due'),
    _dose('mmr-1', 'الحصبة', 'MMR', 12, 'upcoming'),
  ],
};

void main() {
  group('children list', () {
    testWidgets('asks a visitor to sign in', (tester) async {
      signedOut();
      FakeServer();
      await pumpScreen(tester, const VaccinationsScreen());
      expect(find.text('سجّل الدخول للمتابعة'), findsOneWidget);
    });

    testWidgets('invites the first child to be added', (tester) async {
      await signInAs('patient');
      FakeServer().on('GET', '/children', json: []);
      await pumpScreen(tester, const VaccinationsScreen());
      expect(find.text('لم تضف أي طفل بعد'), findsOneWidget);
    });

    testWidgets('shows each child with progress, overdue count and the next dose', (tester) async {
      await signInAs('patient');
      FakeServer().on('GET', '/children', json: [_childJson()]);
      await pumpScreen(tester, const VaccinationsScreen());
      expect(find.text('لينا'), findsOneWidget);
      expect(find.text('أُعطي 1 من 17 جرعة'), findsOneWidget);
      expect(find.text('2 متأخرة'), findsOneWidget);
      expect(find.textContaining('الخماسي'), findsOneWidget);
    });

    testWidgets('adding a child posts the form and reloads the list', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/children', json: [])
        ..on('POST', '/children', status: 201, json: _childJson());
      await pumpScreen(tester, const VaccinationsScreen());

      await tester.tap(find.widgetWithText(FilledButton, 'إضافة طفل').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'لينا');
      await tester.enterText(find.byType(TextFormField).at(1), '2026-08-01');
      await tester.tap(find.widgetWithText(ChoiceChip, 'أنثى'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'إضافة').last);
      await tester.pumpAndSettle();

      final sent = server.jsonOf(server.calls('POST', '/children').single);
      expect(sent, {'name': 'لينا', 'birthDate': '2026-08-01', 'sex': 'female'});
      expect(server.calls('GET', '/children'), hasLength(2));
    });

    testWidgets('a future or badly written birth date is refused before sending', (tester) async {
      await signInAs('patient');
      final server = FakeServer()..on('GET', '/children', json: []);
      await pumpScreen(tester, const VaccinationsScreen());
      await tester.tap(find.widgetWithText(FilledButton, 'إضافة طفل').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'لينا');
      await tester.enterText(find.byType(TextFormField).at(1), '31/01/2026');
      await tester.tap(find.widgetWithText(FilledButton, 'إضافة').last);
      await tester.pumpAndSettle();
      expect(find.text('اكتب التاريخ هكذا: 2026-01-31'), findsOneWidget);
      expect(server.calls('POST', '/children'), isEmpty);
    });
  });

  group('schedule', () {
    Child child() => Child.fromJson(_childJson());

    testWidgets('groups the doses by age and labels each status', (tester) async {
      await signInAs('patient');
      FakeServer().on('GET', '/children/1/vaccinations', json: _plan());
      await pumpScreen(tester, VaccinationPlanScreen(child: child()));
      expect(find.text('عند الولادة'), findsOneWidget);
      expect(find.text('عمر شهرين'), findsOneWidget);
      expect(find.text('عمر سنة'), findsOneWidget);
      expect(find.text('تم'), findsOneWidget);
      expect(find.text('متأخرة'), findsOneWidget);
      expect(find.text('مستحقة الآن'), findsOneWidget);
      expect(find.text('قادمة'), findsOneWidget);
      // Only the doses not yet given offer the button; the given one offers Undo.
      expect(find.text('تم إعطاؤها'), findsNWidgets(3));
      expect(find.text('تراجع'), findsOneWidget);
    });

    testWidgets('says plainly that the schedule is a reference, not the ministry one', (tester) async {
      await signInAs('patient');
      FakeServer().on('GET', '/children/1/vaccinations', json: _plan());
      await pumpScreen(tester, VaccinationPlanScreen(child: child()));
      expect(find.text('جدول مرجعي تقريبي'), findsOneWidget);
    });

    testWidgets('no warning once the schedule is the official one', (tester) async {
      await signInAs('patient');
      FakeServer().on('GET', '/children/1/vaccinations', json: _plan(official: true));
      await pumpScreen(tester, VaccinationPlanScreen(child: child()));
      expect(find.text('جدول مرجعي تقريبي'), findsNothing);
    });

    testWidgets('marking a dose as given sends the chosen date and reloads', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/children/1/vaccinations', json: _plan())
        ..on('PUT', '/children/1/vaccinations/penta-1', json: <String, dynamic>{});
      await pumpScreen(tester, VaccinationPlanScreen(child: child()));

      await tester.tap(find.text('تم إعطاؤها').at(0));
      await tester.pumpAndSettle();
      // The date picker opens on today; confirm it.
      await tester.tap(find.byType(TextButton).last);
      await tester.pumpAndSettle();

      final sent = server.jsonOf(server.calls('PUT', '/children/1/vaccinations/penta-1').single);
      expect(sent['givenOn'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
      expect(server.calls('GET', '/children/1/vaccinations'), hasLength(2));
    });

    testWidgets('undo removes the record', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/children/1/vaccinations', json: _plan())
        ..on('DELETE', '/children/1/vaccinations/bcg', status: 204);
      await pumpScreen(tester, VaccinationPlanScreen(child: child()));
      await tester.tap(find.text('تراجع'));
      await tester.pumpAndSettle();
      expect(server.calls('DELETE', '/children/1/vaccinations/bcg'), hasLength(1));
    });

    testWidgets('removing the child asks first, then deletes', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/children/1/vaccinations', json: _plan())
        ..on('DELETE', '/children/1', status: 204);
      await pumpScreen(tester, VaccinationPlanScreen(child: child()));
      await tester.tap(find.widgetWithText(OutlinedButton, 'حذف الطفل'));
      await tester.pumpAndSettle();
      expect(server.calls('DELETE', '/children/1'), isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'حذف'));
      await tester.pumpAndSettle();
      expect(server.calls('DELETE', '/children/1'), hasLength(1));
    });
  });

  group('layout', () {
    for (final size in const [Size(390, 1600), Size(820, 1400), Size(1280, 1200)]) {
      for (final language in const ['ar', 'en']) {
        testWidgets('both pages fit at ${size.width.toInt()} in $language', (tester) async {
          await signInAs('patient');
          FakeServer()
            ..on('GET', '/children', json: [_childJson(), _childJson(id: 2, name: 'Omar')])
            ..on('GET', '/children/1/vaccinations', json: _plan());
          await pumpScreen(tester, const VaccinationsScreen(), size: size, language: language);
          expect(tester.takeException(), isNull);
          await pumpScreen(tester, VaccinationPlanScreen(child: Child.fromJson(_childJson())), size: size, language: language);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
