import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/screens/patient/pharmacy_directory_screen.dart';
import 'package:shifa_app/services/location_service.dart';

import 'support/test_support.dart';

class _FakeLocation implements LocationService {
  _FakeLocation(this.position);

  final GeoPoint? position;

  @override
  Future<GeoPoint?> current() async => position;
}

Map<String, dynamic> _at(int id, String name, double? lat, double? lng) => {
  ...pharmacyJson(id: id),
  'name': name,
  'latitude': lat,
  'longitude': lng,
};

void main() {
  testWidgets('orders by distance, with unlocated pharmacies last', (
    tester,
  ) async {
    FakeServer().on(
      'GET',
      '/pharmacies',
      json: [
        _at(1, 'Unlocated', null, null),
        _at(2, 'Far', 32.2211, 35.2544),
        _at(3, 'Near', 31.9040, 35.2040),
      ],
    );
    await pumpScreen(
      tester,
      PharmacyDirectoryScreen(
        location: _FakeLocation((latitude: 31.9038, longitude: 35.2034)),
      ),
      language: 'en',
    );

    await tester.tap(find.text('Nearest to me'));
    await tester.pumpAndSettle();

    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(top('Near'), lessThan(top('Far')));
    expect(top('Far'), lessThan(top('Unlocated')));
    expect(find.textContaining('km away'), findsNWidgets(2));
    expect(find.textContaining('straight-line'), findsOneWidget);
  });

  testWidgets('says when the location cannot be read', (tester) async {
    FakeServer().on('GET', '/pharmacies', json: [pharmacyJson()]);
    await pumpScreen(
      tester,
      PharmacyDirectoryScreen(location: _FakeLocation(null)),
      language: 'en',
    );

    await tester.tap(find.text('Nearest to me'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not read your location'), findsOneWidget);
    expect(find.textContaining('km away'), findsNothing);
  });

  testWidgets('the open-only filter hides closed pharmacies', (tester) async {
    FakeServer().on(
      'GET',
      '/pharmacies',
      json: [
        {...pharmacyJson(), 'name': 'Open one', 'openNow': true},
        {...pharmacyJson(id: 2), 'name': 'Closed one', 'openNow': false},
        {...pharmacyJson(id: 3), 'name': 'No hours', 'openNow': null},
      ],
    );
    await pumpScreen(tester, const PharmacyDirectoryScreen(), language: 'en');

    await tester.tap(find.text('Open only'));
    await tester.pumpAndSettle();

    expect(find.text('Open one'), findsOneWidget);
    expect(find.text('Closed one'), findsNothing);
    expect(find.text('No hours'), findsNothing);
  });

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
