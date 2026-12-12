import 'dart:convert';

import 'package:http/http.dart' as http;

import 'location_service.dart';

/// A trip along the roads. It knows nothing about checkpoints or closures.
typedef RoadTrip = ({double km, double minutes});

/// Distances and paths along the roads. Screens take it as a parameter so tests
/// can pass a fake.
abstract class RoutingService {
  /// One trip per destination (null where no road reaches it), or null when the
  /// service cannot be reached.
  Future<List<RoadTrip?>?> trips(GeoPoint from, List<GeoPoint> to);

  /// The points of the road to follow, or null when it cannot be worked out.
  Future<List<GeoPoint>?> path(GeoPoint from, GeoPoint to);
}

/// The public OSRM server, which routes by car on OpenStreetMap roads. It is a
/// shared demo server: run our own before real users depend on it.
class OsrmRoutingService implements RoutingService {
  const OsrmRoutingService();

  /// The server accepts at most 100 points: the user and 99 destinations.
  static const maxDestinations = 99;

  static const _host = 'router.project-osrm.org';

  @override
  Future<List<RoadTrip?>?> trips(GeoPoint from, List<GeoPoint> to) async {
    if (to.isEmpty || to.length > maxDestinations) return null;
    final json = await _get('/table/v1/driving/${_coordinates([from, ...to])}', {
      'sources': '0',
      'annotations': 'distance,duration',
    });
    if (json == null) return null;
    try {
      final metres = (json['distances'] as List).first as List;
      final seconds = (json['durations'] as List).first as List;
      // Index 0 is the user's own point.
      return [
        for (var i = 1; i <= to.length; i++)
          metres[i] == null || seconds[i] == null
              ? null
              : (
                  km: (metres[i] as num) / 1000,
                  minutes: (seconds[i] as num) / 60,
                ),
      ];
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<GeoPoint>?> path(GeoPoint from, GeoPoint to) async {
    final json = await _get('/route/v1/driving/${_coordinates([from, to])}', {
      'overview': 'full',
      'geometries': 'geojson',
    });
    if (json == null) return null;
    try {
      final route = (json['routes'] as List).first as Map;
      final points = (route['geometry'] as Map)['coordinates'] as List;
      return [
        for (final p in points.cast<List<dynamic>>())
          (
            latitude: (p[1] as num).toDouble(),
            longitude: (p[0] as num).toDouble(),
          ),
      ];
    } catch (_) {
      return null;
    }
  }

  static String _coordinates(List<GeoPoint> points) =>
      points.map((p) => '${p.longitude},${p.latitude}').join(';');

  static Future<Map<String, dynamic>?> _get(
    String path,
    Map<String, String> query,
  ) async {
    try {
      final response = await http
          .get(Uri.https(_host, path, query))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) return null;
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return json['code'] == 'Ok' ? json : null;
    } catch (_) {
      return null;
    }
  }
}
