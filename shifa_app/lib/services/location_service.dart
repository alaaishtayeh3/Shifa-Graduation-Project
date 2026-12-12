import 'package:geolocator/geolocator.dart';

/// A point on the map, in degrees.
typedef GeoPoint = ({double latitude, double longitude});

/// Reads where the user is. Screens take it as a parameter so tests can pass a fake.
abstract class LocationService {
  /// Null when location is off, refused or unavailable.
  Future<GeoPoint?> current();
}

class DeviceLocationService implements LocationService {
  const DeviceLocationService();

  /// Long enough to answer the browser's permission question.
  static const timeout = Duration(seconds: 20);

  /// On the web the plugin can wait for hours: an unanswered permission question
  /// never completes, and its own time limit is passed in the wrong unit.
  @override
  Future<GeoPoint?> current() =>
      _read().timeout(timeout, onTimeout: () => null);

  Future<GeoPoint?> _read() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      // Town-level accuracy is enough to order pharmacies.
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
        ),
      );
      return (latitude: position.latitude, longitude: position.longitude);
    } catch (_) {
      return null;
    }
  }
}

/// Straight-line distance in kilometres. Roads and checkpoints make the real trip longer.
double distanceKm(GeoPoint from, GeoPoint to) =>
    Geolocator.distanceBetween(
      from.latitude,
      from.longitude,
      to.latitude,
      to.longitude,
    ) /
    1000;
