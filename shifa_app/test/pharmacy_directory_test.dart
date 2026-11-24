import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/screens/patient/pharmacy_directory_screen.dart';

import 'support/test_support.dart';

void main() {
  testWidgets('directory filters and cards fit mobile, tablet, and desktop', (
    tester,
  ) async {
    FakeServer().on(
      'GET',
      '/pharmacies',
      json: [
        {...pharmacyJson(), 'name': 'Hope Pharmacy', 'area': 'Ramallah'},
        {
          ...pharmacyJson(id: 2, delivery: false),
          'name': 'Care Pharmacy',
          'area': 'Nablus',
          'openNow': false,
          'averageRating': null,
          'ratingCount': 0,
        },
      ],
    );

    const sizes = [Size(390, 844), Size(800, 1024), Size(1280, 900)];
    for (final language in ['en', 'ar']) {
      for (final size in sizes) {
        await pumpScreen(
          tester,
          const PharmacyDirectoryScreen(),
          size: size,
          language: language,
        );

        expect(find.text('Hope Pharmacy'), findsOneWidget);
        expect(find.text('Care Pharmacy'), findsOneWidget);
        expect(
          Directionality.of(tester.element(find.text('Hope Pharmacy'))),
          language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        if (language == 'en') {
          expect(find.text('Open now'), findsOneWidget);
          expect(find.text('Closed now'), findsOneWidget);
          expect(find.text('Delivery available'), findsOneWidget);
          expect(find.text('Delivers'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      }
    }
  });
}
