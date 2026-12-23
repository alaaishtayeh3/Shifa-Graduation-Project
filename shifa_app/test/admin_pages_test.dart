import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/screens/platform_admin/admin_sections.dart';
import 'package:shifa_app/screens/platform_admin/overview_screen.dart';
import 'package:shifa_app/screens/platform_admin/pharmacies_page.dart';
import 'package:shifa_app/services/csv_export.dart';
import 'package:shifa_app/widgets/admin_widgets.dart';

import 'support/test_support.dart';

const _labels = {
  AdminSection.overview: 'Overview',
  AdminSection.users: 'Users',
  AdminSection.pharmacies: 'Pharmacies',
  AdminSection.medicines: 'Medicines',
  AdminSection.orders: 'Orders',
  AdminSection.reports: 'Reports',
  AdminSection.donations: 'Donations',
  AdminSection.reviews: 'Reviews',
  AdminSection.verification: 'Applications',
  AdminSection.complaints: 'Complaints',
  AdminSection.announcements: 'Announcements',
  AdminSection.videos: 'Videos',
  AdminSection.forum: 'Health forum',
  AdminSection.auditLog: 'Activity log',
  AdminSection.settings: 'Settings',
};

Future<void> _open(WidgetTester tester, String label) async {
  final tile = find.widgetWithText(ListTile, label);
  await tester.ensureVisible(tile.first);
  await tester.tap(tile.first);
  await tester.pumpAndSettle();
}

FakeServer _server() => FakeServer()
  ..on(
    'GET',
    '/platform-admin/stats',
    json: {
      'users': 2,
      'pharmacies': 1,
      'medicines': 2,
      'availableOffers': 1,
      'orders': 3,
      'donationsToReview': 0,
      'ratings': 0,
    },
  )
  ..on(
    'GET',
    '/platform-admin/users',
    json: [
      {
        'id': 1,
        'name': 'Test User',
        'email': 'user@example.test',
        'role': 'platform_admin',
        'createdAt': '2026-10-01T10:00:00.000Z',
      },
      {
        'id': 2,
        'name': 'Sara',
        'email': 'sara@example.test',
        'role': 'patient',
        'createdAt': '2026-10-02T10:00:00.000Z',
      },
    ],
  )
  ..on(
    'GET',
    '/platform-admin/pharmacies',
    json: [
      {
        'id': 1,
        'name': 'Hope Pharmacy',
        'area': 'Nablus',
        'adminUserId': null,
        'adminName': null,
        'adminEmail': null,
      },
    ],
  )
  ..on(
    'GET',
    '/pharmacies',
    json: [
      {
        'id': 1,
        'name': 'Hope Pharmacy',
        'area': 'Nablus',
        'phone': '09-000-0000',
        'latitude': 32.22,
        'longitude': 35.26,
        'deliveryAvailable': true,
      },
    ],
  )
  ..on(
    'GET',
    '/medicines',
    json: [
      {
        'id': 1,
        'name': 'Panadol',
        'genericName': 'Paracetamol',
        'strength': '500 mg',
        'category': 'Pain',
        'requiresPrescription': false,
        'offerCount': 1,
      },
      {
        'id': 2,
        'name': 'Amoxil',
        'genericName': 'Amoxicillin',
        'strength': '500 mg',
        'category': 'Antibiotic',
        'requiresPrescription': true,
        'offerCount': 0,
      },
    ],
  )
  ..on(
    'GET',
    '/platform-admin/reports/summary',
    json: {
      'orders': {
        'total': 3,
        'byStatus': {'completed': 2, 'pending': 1},
      },
      'revenue': 50.0,
      'completedByFulfillment': {
        'pickup': {'orders': 1},
        'delivery': {'orders': 1},
      },
      'platform': {
        'users': {'total': 2, 'new': 1},
        'pharmacies': {'total': 1, 'withCompletedOrders': 1},
      },
    },
  )
  ..on('GET', '/platform-admin/reports/sales-by-day', json: [])
  ..on('GET', '/platform-admin/reports/top-pharmacies', json: [])
  ..on('GET', '/platform-admin/reports/top-medicines', json: [])
  ..on('GET', '/donation-review', json: []);

Future<FakeServer> _pumpDashboard(
  WidgetTester tester, {
  Size size = const Size(1280, 2400),
  String language = 'en',
}) async {
  await signInAs('platform_admin');
  final server = _server();
  await pumpScreen(
    tester,
    const PlatformAdminOverviewScreen(),
    size: size,
    language: language,
  );
  return server;
}

void main() {
  testWidgets('every section opens on desktop, in both languages', (
    tester,
  ) async {
    for (final language in ['en', 'ar']) {
      await _pumpDashboard(tester, language: language);
      final tiles = find.byType(ListTile);
      expect(tiles, findsWidgets);
      final controller = DefaultTabController.of(
        tester.element(tiles.first),
      );
      for (final section in AdminSection.values) {
        controller.index = section.index;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$language $section');
      }
      controller.index = 0;
      await tester.pumpAndSettle();
    }
  });

  testWidgets('every section fits a phone and a tablet', (tester) async {
    for (final size in const [Size(390, 844), Size(820, 1100)]) {
      for (final language in ['en', 'ar']) {
        await _pumpDashboard(tester, size: size, language: language);
        final controller = DefaultTabController.of(
          tester.element(find.byType(AppBar).first),
        );
        for (final section in AdminSection.values) {
          controller.index = section.index;
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '$size $language $section',
          );
        }
        controller.index = 0;
        await tester.pumpAndSettle();
      }
    }
  });

  testWidgets('the sidebar lists every section', (tester) async {
    await _pumpDashboard(tester);
    for (final label in _labels.values) {
      expect(find.widgetWithText(ListTile, label), findsOneWidget);
    }
  });

  testWidgets('medicines can be filtered and added to the catalog', (
    tester,
  ) async {
    final server = await _pumpDashboard(tester);
    await _open(tester, 'Medicines');
    expect(find.text('Panadol'), findsOneWidget);
    expect(find.text('Amoxil'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Prescription'));
    await tester.pumpAndSettle();
    expect(find.text('Panadol'), findsNothing);
    expect(find.text('Amoxil'), findsOneWidget);

    server.on(
      'POST',
      '/medicines',
      status: 201,
      json: {
        'id': 3,
        'name': 'Brufen',
        'genericName': 'Ibuprofen',
        'strength': '400 mg',
        'category': 'Pain',
        'requiresPrescription': false,
      },
    );
    await tester.tap(find.text('New medicine'));
    await tester.pumpAndSettle();
    for (final (label, value) in [
      ('Brand name', 'Brufen'),
      ('Generic name', 'Ibuprofen'),
      ('Strength', '400 mg'),
      ('Category', 'Pain'),
    ]) {
      await tester.enterText(find.widgetWithText(TextFormField, label), value);
    }
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();

    final sent = server.calls('POST', '/medicines').single;
    expect(server.jsonOf(sent)['genericName'], 'Ibuprofen');
  });

  testWidgets('the top search opens the page with the result filled in', (
    tester,
  ) async {
    await _pumpDashboard(tester);
    // Start on the users page, so the search has to refresh an open page.
    await _open(tester, 'Users');
    expect(find.text('Test User'), findsWidgets);

    await tester.tap(find.byTooltip('Search everything'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      ),
      'sara',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Sara'));
    await tester.pumpAndSettle();

    expect(
      find.widgetWithText(TextField, 'sara@example.test'),
      findsOneWidget,
    );
    expect(find.text('1–1 of 1'), findsOneWidget);
  });

  testWidgets('exports the shown users as a CSV file', (tester) async {
    final original = CsvExport.save;
    addTearDown(() => CsvExport.save = original);
    String? name;
    String? text;
    CsvExport.save = (fileName, bytes) async {
      name = fileName;
      text = utf8.decode(bytes);
      return true;
    };
    await _pumpDashboard(tester);
    await _open(tester, 'Users');
    await tester.tap(find.text('Export CSV'));
    await tester.pumpAndSettle();

    expect(name, startsWith('shifa-users-'));
    expect(text, contains('sara@example.test'));
  });

  test('a CSV cell cannot start a spreadsheet formula', () {
    final text = utf8.decode(
      CsvExport.build(
        ['a'],
        [
          ['=1+1'],
          ['say "hi", twice'],
        ],
      ),
    );
    expect(text, isNot(contains('\n=1+1')));
    expect(text, contains('"say ""hi"", twice"'));
  });

  testWidgets('an announcement goes to the chosen audience', (tester) async {
    final server = await _pumpDashboard(tester);
    server
      ..on('GET', '/platform-admin/announcements', json: [])
      ..on('POST', '/platform-admin/announcements', status: 201, json: {});
    await _open(tester, 'Announcements');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Patients'));
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Hello');
    await tester.enterText(find.widgetWithText(TextField, 'Message'), 'World');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Send'));
    await tester.pumpAndSettle();

    final sent = server.calls('POST', '/platform-admin/announcements').single;
    expect(server.jsonOf(sent), {
      'audience': 'patients',
      'title': 'Hello',
      'body': 'World',
    });
  });

  testWidgets('pharmacies can be shown on a map', (tester) async {
    await signInAs('platform_admin');
    _server();
    await pumpScreen(
      tester,
      const Scaffold(
        body: SingleChildScrollView(
          child: AdminPharmaciesPage(loadTiles: false),
        ),
      ),
      language: 'en',
    );
    await tester.tap(find.text('Map'));
    await tester.pumpAndSettle();

    expect(find.textContaining('1 of 1 on the map'), findsOneWidget);
    await tester.tap(find.byTooltip('Hope Pharmacy'));
    await tester.pumpAndSettle();
    expect(find.textContaining('09-000-0000'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a phone reaches the other sections through More', (
    tester,
  ) async {
    await _pumpDashboard(tester, size: const Size(390, 844));
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    final settings = find.widgetWithText(ListTile, 'Settings');
    await tester.ensureVisible(settings);
    await tester.tap(settings);
    await tester.pumpAndSettle();
    expect(find.text('Your account'), findsOneWidget);
    expect(find.byType(AdminScaffold), findsOneWidget);
  });
}
