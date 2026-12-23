import 'dart:math' as math;

import '../services/location_service.dart';

/// What the latest report said. [unknown] means nobody reported lately: it must
/// never be shown as open.
enum RoadState { open, congested, closed, unknown }

/// A checkpoint or road point, with the latest report about it if there is one.
class Checkpoint {
  const Checkpoint(
    this.arabicName,
    this.englishName,
    this.position, {
    this.state = RoadState.unknown,
    this.ageMinutes,
    this.entering,
    this.leaving,
    this.fromRayeh = false,
  });

  final String arabicName;
  final String englishName;
  final GeoPoint position;
  final RoadState state;

  /// How old the report was when it was fetched.
  final int? ageMinutes;

  /// The status of each direction as the "رايح وين؟" app wrote it, for example "سالك".
  final String? entering;
  final String? leaving;

  /// True when the status comes from "رايح وين؟" rather than Palestine Data.
  final bool fromRayeh;
}

/// The fixed checkpoints with the live reports laid over them. A report within
/// 300 metres of a fixed checkpoint is about it; the others are added.
List<Checkpoint> withReports(
  List<Checkpoint> reports, {
  List<Checkpoint> fixed = nablusCheckpoints,
}) {
  final left = reports.where((r) => r.state != RoadState.unknown).toList();
  final result = <Checkpoint>[];
  for (final checkpoint in fixed) {
    final index = left.indexWhere(
      (r) => distanceKm(r.position, checkpoint.position) < 0.3,
    );
    if (index < 0) {
      result.add(checkpoint);
      continue;
    }
    final report = left.removeAt(index);
    result.add(
      Checkpoint(
        checkpoint.arabicName,
        checkpoint.englishName,
        checkpoint.position,
        state: report.state,
        ageMinutes: report.ageMinutes,
        entering: report.entering,
        leaving: report.leaving,
        fromRayeh: report.fromRayeh,
      ),
    );
  }
  return [...result, ...left];
}

/// Checkpoints around Nablus that OpenStreetMap lists (ODbL, fetched 2026-12-08).
/// The list is incomplete: add a missing one as another line with its coordinates.
const nablusCheckpoints = [
  Checkpoint('حاجز حوارة', 'Huwara checkpoint', (
    latitude: 32.17801,
    longitude: 35.27345,
  )),
  Checkpoint('حاجز دير شرف', 'Deir Sharaf checkpoint', (
    latitude: 32.25507,
    longitude: 35.18525,
  )),
  Checkpoint('حاجز شافي شمرون', 'Shavei Shomron checkpoint', (
    latitude: 32.26422,
    longitude: 35.18792,
  )),
  Checkpoint('حاجز أريئيل', 'Ariel checkpoint', (
    latitude: 32.10272,
    longitude: 35.16376,
  )),
  Checkpoint('حاجز غرب نابلس (بلا اسم)', 'Unnamed checkpoint west of Nablus', (
    latitude: 32.21508,
    longitude: 35.17977,
  )),
  Checkpoint(
    'حاجز غرب نابلس 2 (بلا اسم)',
    'Unnamed checkpoint west of Nablus 2',
    (latitude: 32.20770, longitude: 35.16294),
  ),
];

/// The checkpoints within [withinMetres] of the road described by [path].
List<Checkpoint> checkpointsAlong(
  List<GeoPoint> path, {
  List<Checkpoint> checkpoints = nablusCheckpoints,
  double withinMetres = 150,
}) => [
  for (final checkpoint in checkpoints)
    if (_isNear(checkpoint.position, path, withinMetres)) checkpoint,
];

bool _isNear(GeoPoint point, List<GeoPoint> path, double metres) {
  // Flat-earth metres around the point: accurate enough over a few hundred metres.
  const metresPerDegree = 111320.0;
  final shrink = math.cos(point.latitude * math.pi / 180);
  (double, double) local(GeoPoint p) => (
    (p.longitude - point.longitude) * metresPerDegree * shrink,
    (p.latitude - point.latitude) * metresPerDegree,
  );

  for (var i = 1; i < path.length; i++) {
    final (ax, ay) = local(path[i - 1]);
    final (bx, by) = local(path[i]);
    final dx = bx - ax;
    final dy = by - ay;
    final length = dx * dx + dy * dy;
    // How far along the segment the closest spot to the point (the origin) is.
    final t = length == 0
        ? 0.0
        : (-(ax * dx + ay * dy) / length).clamp(0.0, 1.0);
    final x = ax + t * dx;
    final y = ay + t * dy;
    if (x * x + y * y <= metres * metres) return true;
  }
  return false;
}
