import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/screens/platform_admin/admin_sections.dart';
import 'package:shifa_app/screens/platform_admin/dashboard_home.dart';

import 'support/test_support.dart';

void main() {
  testWidgets('shows the platform figures the server reports', (tester) async {
    _platformData();
    await _pumpHome(tester, language: 'en');

    expect(find.text('Welcome back, Test User'), findsOneWidget);
    expect(find.text('Total users'), findsOneWidget);
    expect(find.text('Registered pharmacies'), findsOneWidget);
    expect(find.text('31'), findsOneWidget); // ratings
    expect(find.text('Newest accounts'), findsOneWidget);
    expect(find.text('Patient B'), findsOneWidget);
    expect(find.text('Donations waiting for review: 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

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
        expect(find.text('نظرة عامة على المنصة'), findsOneWidget);
        expect(tester.takeException(), isNull);

        _platformData();
        await _pumpHome(tester, language: 'en', size: size);
        expect(
          Directionality.of(
            tester.element(find.byType(PlatformAdminDashboardHome)),
          ),
          TextDirection.ltr,
        );
        expect(find.text('Platform overview'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('the totals open their sections', (tester) async {
    _platformData();
    await signInAs('platform_admin');
    TabController? controller;
    await pumpScreen(
      tester,
      DefaultTabController(
        length: AdminSection.values.length,
        child: Builder(
          builder: (context) {
            controller = DefaultTabController.of(context);
            return const Scaffold(
              body: SingleChildScrollView(child: PlatformAdminDashboardHome()),
            );
          },
        ),
      ),
      language: 'en',
    );

    await tester.tap(find.text('Total users'));
    await tester.pumpAndSettle();
    expect(controller!.index, AdminSection.users.index);
    await tester.tap(find.text('Ratings written'));
    await tester.pumpAndSettle();
    expect(controller!.index, AdminSection.reviews.index);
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
  Size size = const Size(1100, 2400),
}) async {
  await signInAs('platform_admin');
  await pumpScreen(
    tester,
    DefaultTabController(
      length: AdminSection.values.length,
      child: const Scaffold(
        body: SingleChildScrollView(child: PlatformAdminDashboardHome()),
      ),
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
        'orders': {
          'total': 4,
          'byStatus': {'completed': 3, 'pending': 1},
        },
        'revenue': 120.0,
        'platform': {
          'users': {'total': 7, 'new': 2},
          'pharmacies': {'total': 3, 'withCompletedOrders': 2},
        },
      },
    )
    ..on('GET', '/platform-admin/reports/sales-by-day', json: [])
    ..on('GET', '/platform-admin/reports/top-pharmacies', json: [])
    ..on('GET', '/platform-admin/reports/top-medicines', json: [])
    ..on('GET', '/donation-review', json: [])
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
