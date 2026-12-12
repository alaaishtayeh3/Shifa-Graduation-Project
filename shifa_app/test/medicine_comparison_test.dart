import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/medicine.dart';
import 'package:shifa_app/screens/patient/assistant_screen.dart';
import 'package:shifa_app/screens/patient/medicine_comparison_screen.dart';
import 'package:shifa_app/services/cart_store.dart';

import 'support/test_support.dart';

const _comparisonViewports = <String, Size>{
  'phone': Size(390, 1200),
  'tablet': Size(768, 1200),
  'desktop': Size(1440, 1200),
};

const _medicine = Medicine(
  id: '5',
  name: 'Pain relief',
  genericName: 'Paracetamol',
  strength: '500 mg',
  category: 'Analgesic',
  requiresPrescription: false,
  offerCount: 2,
);

void main() {
  testWidgets('renders pharmacy offers and adds an available offer on mobile', (
    tester,
  ) async {
    addTearDown(() {
      for (final item in CartStore.instance.items.toList()) {
        if (item.medicine.id == _medicine.id) CartStore.instance.remove(item);
      }
    });
    final server = FakeServer()
      ..on(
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
          {
            'pharmacyId': 2,
            'pharmacyName': 'Care Pharmacy',
            'area': 'Al-Bireh',
            'price': 13.0,
            'available': false,
          },
        ],
      );

    await pumpScreen(
      tester,
      const MedicineComparisonScreen(medicine: _medicine),
      size: const Size(390, 844),
      language: 'en',
    );

    expect(find.text('Hope Pharmacy'), findsOneWidget);
    expect(find.text('Ramallah'), findsOneWidget);
    expect(find.text('Available'), findsOneWidget);
    expect(find.text('12.50 ₪'), findsOneWidget);
    expect(find.text('Care Pharmacy'), findsOneWidget);
    expect(find.text('Unavailable'), findsNWidgets(2));
    expect(find.text('13.00 ₪'), findsOneWidget);
    expect(server.calls('GET', '/medicines/5/offers'), hasLength(1));

    await tester.tap(find.text('Add to cart'));
    await tester.pumpAndSettle();
    expect(find.text('Pain relief was added to the cart.'), findsOneWidget);
    expect(
      CartStore.instance.items.any((item) => item.medicine.id == _medicine.id),
      isTrue,
    );
    for (final item in CartStore.instance.items.toList()) {
      if (item.medicine.id == _medicine.id) CartStore.instance.remove(item);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows localized empty and retryable error states', (
    tester,
  ) async {
    final server = FakeServer()..on('GET', '/medicines/5/offers', json: []);
    await pumpScreen(
      tester,
      const MedicineComparisonScreen(medicine: _medicine),
      language: 'ar',
    );
    expect(find.text('لا توجد عروض لهذا الدواء حاليًا.'), findsOneWidget);
    expect(server.calls('GET', '/medicines/5/offers'), hasLength(1));

    server.on(
      'GET',
      '/medicines/5/offers',
      json: {'error': 'Unavailable'},
      status: 503,
    );
    await pumpScreen(
      tester,
      MedicineComparisonScreen(key: UniqueKey(), medicine: _medicine),
      language: 'en',
    );
    expect(
      find.text(
        'Could not load pharmacy offers. Check your connection and retry.',
      ),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);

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
  });

  testWidgets('preserves known offer values and marks absent values unknown', (
    tester,
  ) async {
    addTearDown(() {
      for (final item in CartStore.instance.items.toList()) {
        if (item.medicine.id == _medicine.id) CartStore.instance.remove(item);
      }
    });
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
          'pharmacyName': 'Zero price pharmacy',
          'area': 'Ramallah',
          'price': 0,
          'available': true,
        },
        {
          'pharmacyId': 5,
          'pharmacyName': 'Unknown availability pharmacy',
          'area': 'Al-Bireh',
          'price': 4.5,
        },
        {
          'pharmacyId': 6,
          'pharmacyName': 'Unavailable pharmacy',
          'area': 'Al-Bireh',
          'price': 8,
          'available': false,
        },
        {
          'pharmacyId': 7,
          'pharmacyName': 'Available pharmacy',
          'area': 'Ramallah',
          'price': 9,
          'available': true,
        },
      ],
    );

    await pumpScreen(
      tester,
      const MedicineComparisonScreen(medicine: _medicine),
      size: const Size(390, 844),
      language: 'en',
    );

    expect(find.text('Price unknown'), findsOneWidget);
    expect(find.text('Availability unknown'), findsNWidgets(2));
    expect(find.text('0.00 ₪'), findsOneWidget);
    expect(find.text('Unavailable'), findsNWidgets(2));
    expect(find.text('Available'), findsNWidgets(3));

    final offerButtons = tester.widgetList<FilledButton>(
      find.byType(FilledButton),
    );
    expect(offerButtons, hasLength(5));
    expect(
      offerButtons.where((button) => button.onPressed != null),
      hasLength(2),
    );
    expect(
      offerButtons.where((button) => button.onPressed == null),
      hasLength(3),
    );
  });

  testWidgets(
    'localizes unknown offer values in Arabic and keeps add disabled',
    (tester) async {
      FakeServer().on(
        'GET',
        '/medicines/5/offers',
        json: [
          {
            'pharmacyId': 8,
            'pharmacyName': 'Unknown pharmacy',
            'area': 'Ramallah',
          },
        ],
      );

      await pumpScreen(
        tester,
        const MedicineComparisonScreen(medicine: _medicine),
        language: 'ar',
      );

      expect(find.text('السعر غير معروف'), findsOneWidget);
      expect(find.text('التوفر غير معروف'), findsNWidgets(2));
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
    },
  );

  for (final viewport in _comparisonViewports.entries) {
    for (final language in ['ar', 'en']) {
      testWidgets(
        'comparison layout is visible without overflow on ${viewport.key} in $language',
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
            const MedicineComparisonScreen(medicine: _medicine),
            size: viewport.value,
            language: language,
          );

          expect(
            Directionality.of(tester.element(find.text('Hope Pharmacy'))),
            language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          );
          expect(find.text('12.50 ₪'), findsOneWidget);
          expect(
            find.text(language == 'ar' ? 'متوفر' : 'Available'),
            findsOneWidget,
          );
          final addLabel = language == 'ar' ? 'أضف للسلة' : 'Add to cart';
          final addButton = find.widgetWithText(FilledButton, addLabel);
          expect(addButton, findsOneWidget);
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

  testWidgets('comparison assistant action opens the medicine assistant', (
    tester,
  ) async {
    FakeServer().on('GET', '/medicines/5/offers', json: []);
    await pumpScreen(
      tester,
      const MedicineComparisonScreen(medicine: _medicine),
      language: 'en',
    );

    await tester.tap(
      find.text('Information about this medicine from its official label'),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AssistantScreen), findsOneWidget);
  });
}
