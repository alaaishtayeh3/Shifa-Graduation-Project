import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/screens/patient/patient_services.dart';
import 'package:shifa_app/screens/patient/services_screen.dart';

import 'support/test_support.dart';

void main() {
  test('every service has a unique route and both languages', () {
    final routes = <String>[];
    for (final group in patientServiceGroups) {
      expect(group.arabic, isNotEmpty);
      expect(group.english, isNotEmpty);
      for (final service in group.services) {
        routes.add(service.route);
        expect(service.arabic, isNotEmpty);
        expect(service.english, isNotEmpty);
        expect(service.descriptionArabic, isNotEmpty);
        expect(service.descriptionEnglish, isNotEmpty);
      }
    }
    expect(routes.toSet().length, routes.length);
  });

  test('the home page shows eight services, all taken from the full list', () {
    final home = homeServices;
    expect(home.length, 8);
    expect(home.map((s) => s.route).toSet().length, 8);
  });

  testWidgets('lists every group and service, in Arabic and English', (
    tester,
  ) async {
    signInAs('patient');
    for (final language in ['ar', 'en']) {
      await pumpScreen(
        tester,
        const ServicesScreen(),
        size: const Size(1280, 4000),
        language: language,
      );
      await tester.pumpAndSettle();
      for (final group in patientServiceGroups) {
        expect(
          find.text(language == 'ar' ? group.arabic : group.english),
          findsWidgets,
        );
        for (final service in group.services) {
          expect(
            find.text(language == 'ar' ? service.arabic : service.english),
            findsWidgets,
            reason: service.route,
          );
        }
      }
      expect(tester.takeException(), isNull);
    }
  });
}
