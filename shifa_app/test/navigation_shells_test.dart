import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/widgets/admin_widgets.dart';
import 'package:shifa_app/widgets/navigation/patient_shell.dart';

import 'support/test_support.dart';

List<AdminTab> _adminTabs({required bool platform, bool arabic = false}) => [
  AdminTab(
    label: arabic ? 'نظرة عامة' : 'Overview',
    icon: Icons.dashboard_outlined,
    body: const Text('Tab 0'),
  ),
  AdminTab(
    label: arabic
        ? (platform ? 'المستخدمون' : 'الطلبات')
        : (platform ? 'Users' : 'Orders'),
    icon: platform ? Icons.people_outline : Icons.receipt_long_outlined,
    body: const Text('Tab 1'),
  ),
  AdminTab(
    label: arabic
        ? (platform ? 'الصيدليات' : 'المخزون')
        : (platform ? 'Pharmacies' : 'Stock'),
    icon: platform ? Icons.local_pharmacy_outlined : Icons.inventory_2_outlined,
    body: const Text('Tab 2'),
  ),
  AdminTab(
    label: arabic
        ? (platform ? 'التقارير' : 'الصيدلية')
        : (platform ? 'Reports' : 'Pharmacy'),
    icon: Icons.bar_chart_outlined,
    body: const Text('Tab 3'),
  ),
  AdminTab(
    label: arabic
        ? (platform ? 'التبرعات' : 'التقارير')
        : (platform ? 'Donations' : 'Reports'),
    icon: Icons.volunteer_activism_outlined,
    body: const Text('Tab 4'),
  ),
  AdminTab(
    label: arabic
        ? (platform ? 'التقييمات' : 'التبرعات')
        : (platform ? 'Reviews' : 'Donations'),
    icon: Icons.reviews_outlined,
    body: const Text('Tab 5'),
  ),
];

void main() {
  group('patient navigation shell', () {
    testWidgets('mobile keeps cart and notifications within one tap', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        const PatientShell(
          title: 'Home',
          selectedIndex: 0,
          child: Text('Home content'),
        ),
        size: const Size(390, 800),
        language: 'en',
      );

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Cart'), findsOneWidget);
      expect(find.byTooltip('Notifications'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.byType(PatientShell))),
        TextDirection.ltr,
      );
    });

    testWidgets('tablet uses a compact rail and More opens secondary routes', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        const PatientShell(
          title: 'الرئيسية',
          selectedIndex: 0,
          child: Text('المحتوى'),
        ),
        size: const Size(820, 900),
        language: 'ar',
      );

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(
        Directionality.of(tester.element(find.byType(PatientShell))),
        TextDirection.rtl,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationRail),
          matching: find.byIcon(Icons.more_horiz_rounded),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('التنبيهات'), findsOneWidget);
    });

    testWidgets(
      'desktop keeps every destination, with the groups collapsible',
      (tester) async {
        await pumpScreen(
          tester,
          const PatientShell(
            title: 'Home',
            selectedIndex: 0,
            child: Text('Home content'),
          ),
          // Tall enough for every destination: the sidebar scrolls on shorter windows.
          size: const Size(1200, 1400),
          language: 'en',
        );

        expect(find.byType(NavigationRail), findsNothing);
        // Only the group holding the current page starts open.
        expect(find.widgetWithText(ListTile, 'Medicines'), findsOneWidget);
        expect(
          find.widgetWithText(ListTile, 'Child vaccinations'),
          findsNothing,
        );
        for (final heading in [
          'Your orders',
          'Your health',
          'Community',
          'Your account',
        ]) {
          await tester.tap(find.text(heading));
          await tester.pumpAndSettle();
        }
        expect(
          find.widgetWithText(ListTile, 'Child vaccinations'),
          findsOneWidget,
        );
        expect(find.widgetWithText(ListTile, 'My orders'), findsOneWidget);
        expect(find.widgetWithText(ListTile, 'Notifications'), findsOneWidget);
        expect(find.widgetWithText(ListTile, 'My account'), findsOneWidget);
      },
    );
  });

  group('administration navigation shell', () {
    testWidgets('platform admin mobile navigation follows Arabic RTL', (
      tester,
    ) async {
      await signInAs('platform_admin');
      await pumpScreen(
        tester,
        AdminScaffold(
          title: 'لوحة الإدارة',
          roles: const {'platform_admin'},
          tabs: _adminTabs(platform: true, arabic: true),
        ),
        size: const Size(390, 800),
        language: 'ar',
      );

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.byType(AdminScaffold))),
        TextDirection.rtl,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('المزيد'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('التقارير'), findsOneWidget);
    });

    for (final role in ['pharmacy_admin', 'platform_admin']) {
      testWidgets('$role exposes responsive destinations and More tabs', (
        tester,
      ) async {
        await signInAs(role);
        final platform = role == 'platform_admin';
        final tabs = _adminTabs(platform: platform);
        await pumpScreen(
          tester,
          AdminScaffold(
            title: platform ? 'Platform dashboard' : 'Pharmacy dashboard',
            roles: {role},
            tabs: tabs,
          ),
          size: const Size(390, 800),
          language: 'en',
        );

        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.text('Tab 0'), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('More'),
          ),
        );
        await tester.pumpAndSettle();
        final moreTab = platform ? 'Reports' : 'Pharmacy';
        expect(find.text(moreTab), findsOneWidget);
        await tester.tap(find.text(moreTab).last);
        await tester.pumpAndSettle();
        expect(find.text('Tab 3'), findsOneWidget);

        await pumpScreen(
          tester,
          AdminScaffold(
            title: platform ? 'Platform dashboard' : 'Pharmacy dashboard',
            roles: {role},
            tabs: tabs,
          ),
          size: const Size(820, 900),
          language: 'en',
        );
        expect(find.byType(NavigationRail), findsOneWidget);
        expect(find.byType(NavigationBar), findsNothing);

        await pumpScreen(
          tester,
          AdminScaffold(
            title: platform ? 'Platform dashboard' : 'Pharmacy dashboard',
            roles: {role},
            tabs: tabs,
          ),
          size: const Size(1200, 900),
          language: 'en',
        );
        expect(find.byType(NavigationRail), findsNothing);
        expect(find.widgetWithText(ListTile, tabs[1].label), findsOneWidget);
      });
    }
  });
}
