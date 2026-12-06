import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/screens/platform_admin/dashboard_home.dart';

import 'support/test_support.dart';

void main() {
  testWidgets(
    'shows live platform counts, live pharmacies, and labeled samples',
    (tester) async {
      _platformData();
      await _pumpHome(tester, language: 'en');

      expect(find.text('Welcome back, Test User'), findsOneWidget);
      expect(find.text('Total users'), findsOneWidget);
      expect(find.text('Patients'), findsOneWidget);
      expect(find.text('Pharmacies'), findsNWidgets(2));
      expect(find.text('Orders'), findsOneWidget);
      expect(find.text('Active pharmacies (30d)'), findsOneWidget);
      expect(find.text('LIVE DATA'), findsOneWidget);
      expect(find.text('3'), findsWidgets); // patients and pharmacies
      expect(find.text('2'), findsWidgets); // active pharmacies
      expect(find.text('Hope Pharmacy Live'), findsOneWidget);
      expect(find.text('Recent activity'), findsOneWidget);
      expect(find.text('Recent orders'), findsOneWidget);
      expect(
        find.text(
          'Illustrative sample only; this is not live platform activity.',
        ),
        findsNWidgets(2),
      );
      expect(find.textContaining('DEMO-01'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'supports Arabic RTL and English LTR across phone, tablet and desktop',
    (tester) async {
      for (final size in const [
        Size(390, 844),
        Size(820, 900),
        Size(1280, 900),
      ]) {
        _platformData();
        await _pumpHome(tester, language: 'ar', size: size);
        expect(
          Directionality.of(
            tester.element(find.byType(PlatformAdminDashboardHome)),
          ),
          TextDirection.rtl,
        );
        expect(find.text('ملخص المنصة'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      _platformData();
      await _pumpHome(tester, language: 'en', size: const Size(1280, 900));
      expect(
        Directionality.of(
          tester.element(find.byType(PlatformAdminDashboardHome)),
        ),
        TextDirection.ltr,
      );
      expect(find.text('Platform at a glance'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('dashboard shortcuts select the existing admin sections', (
    tester,
  ) async {
    _platformData();
    await signInAs('platform_admin');
    TabController? controller;
    await pumpScreen(
      tester,
      DefaultTabController(
        length: 6,
        child: Builder(
          builder: (context) {
            controller = DefaultTabController.of(context);
            return const SingleChildScrollView(
              child: PlatformAdminDashboardHome(),
            );
          },
        ),
      ),
      language: 'en',
    );

    await tester.tap(find.text('Users').first);
    await tester.pumpAndSettle();
    expect(controller!.index, 1);
    await tester.tap(find.text('Reviews').first);
    await tester.pumpAndSettle();
    expect(controller!.index, 5);
  });

  testWidgets('shows the existing retry state when platform stats fail', (
    tester,
  ) async {
    FakeServer().on(
      'GET',
      '/platform-admin/stats',
      status: 503,
      json: {'error': 'offline'},
    );
    await _pumpHome(tester, language: 'en');

    expect(find.textContaining('offline'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}

Future<void> _pumpHome(
  WidgetTester tester, {
  required String language,
  Size size = const Size(1100, 1200),
}) async {
  await signInAs('platform_admin');
  await pumpScreen(
    tester,
    const DefaultTabController(
      length: 6,
      child: SingleChildScrollView(child: PlatformAdminDashboardHome()),
    ),
    language: language,
    size: size,
  );
}

void _platformData() {
  FakeServer()
    ..on(
      'GET',
      '/platform-admin/stats',
      json: {
        'users': 7,
        'pharmacies': 3,
        'medicines': 12,
        'availableOffers': 9,
        'orders': 18,
        'donationsToReview': 2,
        'ratings': 31,
      },
    )
    ..on(
      'GET',
      '/platform-admin/reports/summary',
      json: {
        'platform': {
          'pharmacies': {'total': 3, 'withCompletedOrders': 2},
        },
      },
    )
    ..on(
      'GET',
      '/platform-admin/users',
      json: [
        {
          'id': 1,
          'name': 'Admin',
          'email': 'admin@example.test',
          'role': 'platform_admin',
        },
        {
          'id': 2,
          'name': 'Patient A',
          'email': 'a@example.test',
          'role': 'patient',
        },
        {
          'id': 3,
          'name': 'Patient B',
          'email': 'b@example.test',
          'role': 'patient',
        },
        {
          'id': 4,
          'name': 'Pharmacy Admin',
          'email': 'pharmacy@example.test',
          'role': 'pharmacy_admin',
        },
      ],
    )
    ..on(
      'GET',
      '/platform-admin/pharmacies',
      json: [
        {
          'id': 1,
          'name': 'Hope Pharmacy Live',
          'area': 'Ramallah',
          'adminUserId': 4,
          'adminName': 'Pharmacy Admin',
          'adminEmail': 'pharmacy@example.test',
        },
      ],
    );
}
