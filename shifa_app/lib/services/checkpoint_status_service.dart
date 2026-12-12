import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/checkpoints.dart';
import 'location_service.dart';

/// Latest reports about checkpoints and roads. Screens take it as a parameter so
/// tests can pass a fake.
abstract class CheckpointStatusService {
  /// Reports around Nablus, or null when the service cannot be reached.
  Future<List<Checkpoint>?> nearNablus();
}

/// Reads Palestine Data (https://live-api.zaidlab.xyz/docs/partner), which works
/// the state out from public road-report channels. It is not an official source,
/// it needs no key, and it asks to be credited wherever its data is shown.
/// The request names a fixed point in Nablus, never the user's position.
class PalestineDataStatusService implements CheckpointStatusService {
  const PalestineDataStatusService();

  static final _url = Uri.https('live-api.zaidlab.xyz', '/v2/checkpoints/nearby', {
    'lat': '32.2211',
    'lon': '35.2544',
    'radius_km': '20',
    'limit': '50',
  });

  @override
  Future<List<Checkpoint>?> nearNablus() async {
    try {
      final response = await http.get(_url).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) return null;
      return parse(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  static List<Checkpoint> parse(Map<String, dynamic> json) => [
    for (final row in (json['results'] as List).whereType<Map<String, dynamic>>())
      if (row['lat'] is num && row['lon'] is num && row['name'] is String)
        Checkpoint(
          row['name'] as String,
          row['name_en'] as String? ?? row['name'] as String,
          _point(row['lat'] as num, row['lon'] as num),
          state: switch (row['flow']) {
            'open' => RoadState.open,
            'congested' || 'slow' => RoadState.congested,
            'closed' => RoadState.closed,
            _ => RoadState.unknown,
          },
          ageMinutes: (row['age_minutes'] as num?)?.round(),
        ),
  ];

  static GeoPoint _point(num latitude, num longitude) =>
      (latitude: latitude.toDouble(), longitude: longitude.toDouble());
}
