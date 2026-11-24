import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/medicine.dart';
import 'package:shifa_app/screens/patient/assistant_screen.dart';
import 'package:shifa_app/screens/patient/medicine_detail_screen.dart';
import 'package:shifa_app/screens/patient/notifications_screen.dart';

import 'support/test_support.dart';

const _detailViewports = <String, Size>{
  'phone': Size(390, 1200),
  'tablet': Size(768, 1200),
  'desktop': Size(1440, 1200),
};

void main() {
  testWidgets('medicine details show catalog facts and live pharmacy offers', (
    tester,
  ) async {
    FakeServer().on(
      'GET',
      '/medicines/5/offers',
      json: [
        {
          'pharmacyId': 1,
          'pharmacyName': 'Hope Pharmacy',
          'area': 'Ramallah',
          'price': 12.5,
          'available': true,
        },
      ],
    );

    await pumpScreen(
      tester,
      const MedicineDetailScreen(
        medicine: Medicine(
          id: '5',
          name: 'Test medicine',
          genericName: 'Active ingredient',
          strength: '500 mg',
          category: 'Pain relief',
          requiresPrescription: true,
          offerCount: 1,
        ),
      ),
      language: 'en',
    );

    expect(find.text('Test medicine'), findsOneWidget);
    expect(find.text('Active ingredient'), findsWidgets);
    expect(find.text('500 mg'), findsOneWidget);
    expect(find.text('Prescription required'), findsOneWidget);
    expect(find.text('Hope Pharmacy'), findsOneWidget);
    expect(find.text('12.50 ₪'), findsOneWidget);
  });

  testWidgets('medicine details fit a narrow mobile viewport', (tester) async {
    FakeServer().on(
      'GET',
      '/medicines/5/offers',
      json: [
        {
          'pharmacyId': 1,
          'pharmacyName': 'Hope Pharmacy',
          'area': 'Ramallah',
          'price': 12.5,
          'available': true,
        },
      ],
    );

    await pumpScreen(
      tester,
      const MedicineDetailScreen(
        medicine: Medicine(
          id: '5',
          name: 'Test medicine',
          genericName: 'Active ingredient',
          strength: '500 mg',
          category: 'Pain relief',
          requiresPrescription: true,
        ),
      ),
      size: const Size(390, 844),
      language: 'en',
    );

    expect(find.text('Prescription required'), findsOneWidget);
    expect(find.text('Hope Pharmacy'), findsOneWidget);
    expect(find.byTooltip('Add to cart'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'medicine detail marks missing offer values as unknown in Arabic',
    (tester) async {
      FakeServer().on(
        'GET',
        '/medicines/5/offers',
        json: [
          {
            'pharmacyId': 3,
            'pharmacyName': 'No price pharmacy',
            'area': 'Ramallah',
            'available': true,
          },
          {
            'pharmacyId': 4,
            'pharmacyName': 'Unknown availability pharmacy',
            'area': 'Al-Bireh',
            'price': 4.5,
          },
        ],
      );

      await pumpScreen(
        tester,
        const MedicineDetailScreen(
          medicine: Medicine(
            id: '5',
            name: 'Test medicine',
            genericName: 'Active ingredient',
            strength: '500 mg',
            category: 'Pain relief',
            requiresPrescription: false,
          ),
        ),
        language: 'ar',
      );

      expect(find.text('السعر غير معروف'), findsOneWidget);
      expect(find.text('التوفر غير معروف'), findsOneWidget);
      final addButtons = tester.widgetList<IconButton>(
        find.widgetWithIcon(IconButton, Icons.add_shopping_cart_rounded),
      );
      expect(
        addButtons.where((button) => button.onPressed == null),
        hasLength(2),
      );
    },
  );

  testWidgets('medicine detail shows a localized empty offers state', (
    tester,
  ) async {
    final server = FakeServer()..on('GET', '/medicines/5/offers', json: []);

    await pumpScreen(
      tester,
      const MedicineDetailScreen(
        medicine: Medicine(
          id: '5',
          name: 'Test medicine',
          genericName: 'Active ingredient',
          strength: '500 mg',
          category: 'Pain relief',
          requiresPrescription: false,
        ),
      ),
      language: 'ar',
    );

    expect(find.text('لا توجد عروض لهذا الدواء حاليًا.'), findsOneWidget);
    expect(server.calls('GET', '/medicines/5/offers'), hasLength(1));
  });

  testWidgets('medicine detail shows localized error and retries on demand', (
    tester,
  ) async {
    final server = FakeServer()
      ..on(
        'GET',
        '/medicines/5/offers',
        json: {'error': 'Unavailable'},
        status: 503,
      );

    await pumpScreen(
      tester,
      const MedicineDetailScreen(
        medicine: Medicine(
          id: '5',
          name: 'Test medicine',
          genericName: 'Active ingredient',
          strength: '500 mg',
          category: 'Pain relief',
          requiresPrescription: false,
        ),
      ),
      language: 'en',
    );

    expect(
      find.text(
        'Could not load pharmacy offers. Check your connection and retry.',
      ),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);
    expect(server.calls('GET', '/medicines/5/offers'), hasLength(1));

    server.on(
      'GET',
      '/medicines/5/offers',
      json: [
        {
          'pharmacyId': 1,
          'pharmacyName': 'Hope Pharmacy',
          'area': 'Ramallah',
          'price': 12.5,
          'available': true,
        },
      ],
    );
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Hope Pharmacy'), findsOneWidget);
    expect(server.calls('GET', '/medicines/5/offers'), hasLength(2));
  });

  for (final viewport in _detailViewports.entries) {
    for (final language in ['ar', 'en']) {
      testWidgets(
        'detail layout is visible without overflow on ${viewport.key} in $language',
        (tester) async {
          FakeServer().on(
            'GET',
            '/medicines/5/offers',
            json: [
              {
                'pharmacyId': 1,
                'pharmacyName': 'Hope Pharmacy',
                'area': 'Ramallah',
                'price': 12.5,
                'available': true,
              },
            ],
          );
          await pumpScreen(
            tester,
            const MedicineDetailScreen(
              medicine: Medicine(
                id: '5',
                name: 'Test medicine',
                genericName: 'Active ingredient',
                strength: '500 mg',
                category: 'Pain relief',
                requiresPrescription: true,
              ),
            ),
            size: viewport.value,
            language: language,
          );

          expect(
            Directionality.of(tester.element(find.text('Test medicine'))),
            language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          );
          expect(find.text('Hope Pharmacy'), findsOneWidget);
          expect(find.text('12.50 ₪'), findsOneWidget);
          final addTooltip = language == 'ar' ? 'أضف إلى السلة' : 'Add to cart';
          final addButton = find.byTooltip(addTooltip);
          expect(addButton, findsOneWidget);
          expect(tester.getSize(addButton).width, greaterThanOrEqualTo(48));
          expect(tester.getSize(addButton).height, greaterThanOrEqualTo(48));

          final pharmacyCenter = tester.getCenter(find.text('Hope Pharmacy'));
          final addCenter = tester.getCenter(addButton);
          if (viewport.value.width < 520) {
            expect(addCenter.dy, greaterThan(pharmacyCenter.dy));
          } else {
            expect(
              language == 'ar'
                  ? addCenter.dx < pharmacyCenter.dx
                  : addCenter.dx > pharmacyCenter.dx,
              isTrue,
            );
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('detail assistant and comparison actions navigate correctly', (
    tester,
  ) async {
    FakeServer().on(
      'GET',
      '/medicines/5/offers',
      json: [
        {
          'pharmacyId': 1,
          'pharmacyName': 'Hope Pharmacy',
          'area': 'Ramallah',
          'price': 12.5,
          'available': true,
        },
      ],
    );
    await pumpScreen(
      tester,
      const MedicineDetailScreen(
        medicine: Medicine(
          id: '5',
          name: 'Test medicine',
          genericName: 'Active ingredient',
          strength: '500 mg',
          category: 'Pain relief',
          requiresPrescription: false,
        ),
      ),
      language: 'en',
    );

    await tester.tap(find.text('Official label information'));
    await tester.pumpAndSettle();
    expect(find.byType(AssistantScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Compare all offers'));
    await tester.tap(find.text('Compare all offers'));
    await tester.pumpAndSettle();
    expect(find.text('Compare offers'), findsOneWidget);
    expect(find.text('Hope Pharmacy'), findsOneWidget);
  });

  testWidgets('notifications use the existing patient alerts endpoint', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer();
    server.on(
      'GET',
      '/alerts',
      json: [
        {
          'type': 'low_supply',
          'severity': 'warning',
          'scheduleId': 2,
          'medicineName': 'Daily medicine',
          'daysLeft': 1,
          'dosesRemaining': 2,
          'time': null,
        },
      ],
    );

    await pumpScreen(tester, const NotificationsScreen(), language: 'en');

    expect(server.calls('GET', '/alerts'), hasLength(1));
    expect(find.textContaining('Daily medicine'), findsOneWidget);
    expect(find.text('Reminders'), findsWidgets);
  });
}
