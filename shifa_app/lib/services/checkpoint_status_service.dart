import '../data/checkpoints.dart';
import 'api_http.dart';
import 'location_service.dart';

/// Latest checkpoint reports with positions. Screens take it as a parameter so tests can
/// pass a fake.
abstract class CheckpointStatusService {
  /// Checkpoints across the West Bank, or null when the reports cannot be reached.
  Future<List<Checkpoint>?> latest();
}

/// Asks the Shifa server, which gathers positions from Palestine Data
/// (https://live-api.zaidlab.xyz) across the West Bank and lays the fresher status from
/// the "رايح وين؟" app on top where the names match. Both ask to be credited.
class ShifaRoadMapService implements CheckpointStatusService {
  const ShifaRoadMapService();

  @override
  Future<List<Checkpoint>?> latest() async {
    try {
      final json = await ApiHttp.send(
        'GET',
        '/roads/map',
        auth: false,
        // The server may need several seconds the first time it asks the whole West Bank.
        timeout: const Duration(seconds: 45),
      );
      return parse(json as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static List<Checkpoint> parse(Map<String, dynamic> json) => [
    for (final row
        in (json['checkpoints'] as List? ?? const [])
            .whereType<Map<String, dynamic>>())
      if (row['lat'] is num && row['lon'] is num && row['name'] is String)
        Checkpoint(
          row['name'] as String,
          row['nameEn'] as String? ?? row['name'] as String,
          _point(row['lat'] as num, row['lon'] as num),
          state: switch (row['state']) {
            'open' => RoadState.open,
            'congested' => RoadState.congested,
            'closed' => RoadState.closed,
            _ => RoadState.unknown,
          },
          ageMinutes: (row['ageMinutes'] as num?)?.round(),
          entering: row['entering'] as String?,
          leaving: row['leaving'] as String?,
          fromRayeh: row['source'] == 'aweenrayeh',
        ),
  ];

  static GeoPoint _point(num latitude, num longitude) =>
      (latitude: latitude.toDouble(), longitude: longitude.toDouble());
}
