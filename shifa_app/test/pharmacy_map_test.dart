import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:shifa_app/data/checkpoints.dart';
import 'package:shifa_app/screens/patient/pharmacy_map_screen.dart';
import 'package:shifa_app/services/checkpoint_status_service.dart';
import 'package:shifa_app/services/location_service.dart';
import 'package:shifa_app/services/routing_service.dart';

import 'support/test_support.dart';

class _FakeLocation implements LocationService {
  @override
  Future<GeoPoint?> current() async => (latitude: 32.2200, longitude: 35.2540);
}

class _SlowLocation implements LocationService {
  final answer = Completer<GeoPoint?>();

  @override
  Future<GeoPoint?> current() => answer.future;
}

/// A browser whose permission question is never answered.
class _SilentBrowser extends GeolocatorPlatform {
  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.denied;

  @override
  Future<LocationPermission> requestPermission() =>
      Completer<LocationPermission>().future;
}

class _FakeReports implements CheckpointStatusService {
  _FakeReports([this.reports = const []]);

  List<Checkpoint>? reports;

  @override
  Future<List<Checkpoint>?> latest() async => reports;
}

/// Makes the place that is closest in a straight line the longest drive.
class _FakeRouting implements RoutingService {
  _FakeRouting({this.available = true});

  final bool available;
  GeoPoint? routedTo;

  @override
  Future<List<RoadTrip?>?> trips(GeoPoint from, List<GeoPoint> to) async =>
      available
      ? [
          for (var i = 0; i < to.length; i++)
            (km: (to.length - i).toDouble(), minutes: 4.2),
        ]
      : null;

  @override
  Future<List<GeoPoint>?> path(GeoPoint from, GeoPoint to) async {
    routedTo = to;
    return [from, to];
  }
}

Map<String, dynamic> _at(int id, String name, double? lat, double? lng) => {
  ...pharmacyJson(id: id),
  'name': name,
  'area': 'Nablus',
  'latitude': lat,
  'longitude': lng,
};

void main() {
  testWidgets('numbers pharmacies in the same area from the nearest', (
    tester,
  ) async {
    FakeServer().on(
      'GET',
      '/pharmacies',
      json: [
        _at(1, 'Farther', 32.2300, 35.2700),
        _at(2, 'Nearer', 32.2211, 35.2544),
        _at(3, 'No location', null, null),
      ],
    );
    await pumpScreen(
      tester,
      PharmacyMapScreen(
        location: _FakeLocation(),
        reports: _FakeReports(),
        loadTiles: false,
      ),
      language: 'en',
      size: const Size(800, 1400),
    );

    await tester.tap(find.text('Use my location'));
    await tester.pumpAndSettle();

    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(top('Nearer'), lessThan(top('Farther')));
    expect(find.textContaining('km away'), findsNWidgets(2));
    expect(find.text('No location'), findsNothing);
    expect(find.textContaining('not on the map): 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a phone in Arabic', (tester) async {
    FakeServer().on(
      'GET',
      '/pharmacies',
      json: [_at(1, 'صيدلية', 32.2211, 35.2544)],
    );
    await pumpScreen(
      tester,
      PharmacyMapScreen(reports: _FakeReports(), loadTiles: false),
      size: const Size(390, 844),
    );

    expect(find.byKey(const ValueKey('marker-1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  Future<_FakeRouting> openAndSearch(
    WidgetTester tester, {
    required bool available,
  }) async {
    FakeServer().on(
      'GET',
      '/pharmacies',
      json: [
        _at(1, 'Farther', 32.2300, 35.2700),
        _at(2, 'Nearer', 32.2211, 35.2544),
      ],
    );
    final routing = _FakeRouting(available: available);
    await pumpScreen(
      tester,
      PharmacyMapScreen(
        location: _FakeLocation(),
        routing: routing,
        reports: _FakeReports(),
        loadTiles: false,
      ),
      language: 'en',
      size: const Size(800, 1400),
    );
    await tester.tap(find.text('Nearest pharmacy by road'));
    await tester.pumpAndSettle();
    return routing;
  }

  testWidgets('orders by the road, not the straight line, and draws it', (
    tester,
  ) async {
    final routing = await openAndSearch(tester, available: true);

    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(top('Farther'), lessThan(top('Nearer')));
    expect(find.textContaining('1.0 km by road'), findsOneWidget);
    expect(routing.routedTo?.latitude, 32.2300);
    expect(tester.takeException(), isNull);
  });

  testWidgets('falls back to straight lines when routing is down', (
    tester,
  ) async {
    await openAndSearch(tester, available: false);

    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(top('Nearer'), lessThan(top('Farther')));
    expect(
      find.textContaining('Road distances are unavailable'),
      findsOneWidget,
    );
    expect(find.textContaining('km by road'), findsNothing);
  });

  testWidgets('gives up when the location never answers', (tester) async {
    final real = GeolocatorPlatform.instance;
    GeolocatorPlatform.instance = _SilentBrowser();
    addTearDown(() => GeolocatorPlatform.instance = real);

    var done = false;
    GeoPoint? result;
    unawaited(
      const DeviceLocationService().current().then((value) {
        done = true;
        result = value;
      }),
    );
    await tester.pump(DeviceLocationService.timeout);

    expect(done, isTrue);
    expect(result, isNull);
  });

  testWidgets('setting the position on the map stops the wait', (tester) async {
    FakeServer().on(
      'GET',
      '/pharmacies',
      json: [_at(1, 'Only', 32.2211, 35.2544)],
    );
    final location = _SlowLocation();
    final routing = _FakeRouting();
    await pumpScreen(
      tester,
      PharmacyMapScreen(
        location: location,
        routing: routing,
        reports: _FakeReports(),
        loadTiles: false,
      ),
      language: 'en',
      size: const Size(800, 1400),
    );

    // The spinner never settles, so pump instead of pumpAndSettle.
    await tester.tap(find.text('Use my location'));
    await tester.pump();
    await tester.tap(find.text('Set it on the map'));
    await tester.pump();
    await tester.tapAt(
      tester.getTopLeft(find.byType(FlutterMap)) + const Offset(60, 60),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    // A late answer must not move the user away from the chosen point.
    location.answer.complete((latitude: 0.0, longitude: 0.0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nearest pharmacy by road'));
    await tester.pumpAndSettle();

    expect(find.textContaining('km by road'), findsOneWidget);
    expect(find.textContaining('Could not read'), findsNothing);
  });

  test('finds a checkpoint between two far apart points of a road', () {
    const huwara = (latitude: 32.17801, longitude: 35.27345);
    final through = [
      (latitude: huwara.latitude + 0.02, longitude: huwara.longitude),
      (latitude: huwara.latitude - 0.02, longitude: huwara.longitude),
    ];
    // About 470 metres to the east.
    final beside = [
      for (final p in through)
        (latitude: p.latitude, longitude: p.longitude + 0.005),
    ];

    expect(checkpointsAlong(through).map((c) => c.englishName), [
      'Huwara checkpoint',
    ]);
    expect(checkpointsAlong(beside), isEmpty);
  });

  testWidgets('warns when the drawn route passes a checkpoint', (tester) async {
    // The straight fake route from the user to here crosses Huwara.
    FakeServer().on(
      'GET',
      '/pharmacies',
      json: [_at(1, 'South', 32.13602, 35.29290)],
    );
    await pumpScreen(
      tester,
      PharmacyMapScreen(
        location: _FakeLocation(),
        routing: _FakeRouting(),
        reports: _FakeReports(),
        loadTiles: false,
      ),
      language: 'en',
      size: const Size(800, 1400),
    );
    expect(find.textContaining('The route shown passes'), findsNothing);

    await tester.tap(find.text('Nearest pharmacy by road'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('The route shown passes: Huwara checkpoint'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  test('reads a report and never turns unknown into open', () {
    final reports = ShifaRoadMapService.parse({
      'checkpoints': [
        {
          'name': 'حوارة',
          'nameEn': 'Huwara',
          'lat': 32.178,
          'lon': 35.2735,
          'state': 'closed',
          'ageMinutes': 33,
          'source': 'palestinedata',
        },
        {
          'name': 'صرة',
          'nameEn': 'Surra',
          'lat': 32.232,
          'lon': 35.205,
          'state': 'unknown',
          'source': 'palestinedata',
        },
        {
          'name': 'بزاريا',
          'nameEn': 'Bazzariya',
          'lat': 32.246,
          'lon': 35.17,
          'state': 'congested',
          'entering': 'أزمة',
          'leaving': 'سالك',
          'source': 'aweenrayeh',
        },
        {'name': 'بلا موقع', 'state': 'open'},
      ],
    });
    expect(reports.map((r) => r.state), [
      RoadState.closed,
      RoadState.unknown,
      RoadState.congested,
    ]);

    final merged = withReports(reports);
    final huwara = merged.singleWhere((c) => c.arabicName == 'حاجز حوارة');
    expect(huwara.state, RoadState.closed);
    expect(huwara.ageMinutes, 33);
    expect(merged.length, nablusCheckpoints.length + 1);
    final bazzariya = merged.singleWhere((c) => c.englishName == 'Bazzariya');
    expect(bazzariya.fromRayeh, isTrue);
    expect(bazzariya.entering, 'أزمة');
    expect(bazzariya.leaving, 'سالك');
  });

  testWidgets('shows reports and refreshes them while open', (tester) async {
    FakeServer().on(
      'GET',
      '/pharmacies',
      json: [_at(1, 'Only', 32.2211, 35.2544)],
    );
    final reports = _FakeReports([
      const Checkpoint(
        'عورتا',
        'Awarta',
        (latitude: 32.17, longitude: 35.305),
        state: RoadState.closed,
        ageMinutes: 12,
      ),
    ]);
    await pumpScreen(
      tester,
      PharmacyMapScreen(reports: reports, loadTiles: false),
      language: 'en',
      size: const Size(800, 1400),
    );

    await tester.tap(find.text('Closed or congested checkpoints (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Awarta'), findsOneWidget);
    expect(find.textContaining('closed'), findsWidgets);
    expect(find.textContaining('12 min ago'), findsOneWidget);

    reports.reports = null;
    await tester.pump(const Duration(minutes: 2));
    await tester.pumpAndSettle();
    expect(find.textContaining('reports are unavailable'), findsOneWidget);
    expect(find.text('Awarta'), findsNothing);
  });
}
