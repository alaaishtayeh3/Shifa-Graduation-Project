import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../app/app_routes.dart';
import '../../data/checkpoints.dart';
import '../../l10n/app_locale.dart';
import '../../models/pharmacy_profile.dart';
import '../../services/checkpoint_status_service.dart';
import '../../services/location_service.dart';
import '../../services/patient_api.dart';
import '../../services/routing_service.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// Pharmacies on an OpenStreetMap map, numbered from the nearest once the user
/// shares a location.
class PharmacyMapScreen extends StatefulWidget {
  const PharmacyMapScreen({
    super.key,
    this.initialArea,
    this.location = const DeviceLocationService(),
    this.routing = const OsrmRoutingService(),
    this.reports = const ShifaRoadMapService(),
    this.loadTiles = true,
  });

  final String? initialArea;
  final LocationService location;
  final RoutingService routing;
  final CheckpointStatusService reports;

  /// Tests turn the background map off so nothing is downloaded.
  final bool loadTiles;

  @override
  State<PharmacyMapScreen> createState() => _PharmacyMapScreenState();
}

class _PharmacyMapScreenState extends State<PharmacyMapScreen> {
  late String? _area = widget.initialArea;
  GeoPoint? _position;
  bool _locating = false;
  int? _selectedId;

  /// While true, the next tap on the map sets the user's position.
  bool _picking = false;

  /// Road trips by pharmacy id, once the user asked for the nearest.
  Map<int, RoadTrip>? _trips;
  List<GeoPoint>? _path;
  bool _searching = false;

  /// Raised whenever the answers on screen stop being valid, so that a slow
  /// reply for an older position or area is dropped.
  int _request = 0;

  /// Fixed checkpoints, with live reports once they arrive.
  List<Checkpoint> _checkpoints = nablusCheckpoints;
  bool _reportsFailed = false;
  Timer? _refresh;

  static const _refreshEvery = Duration(minutes: 2);

  @override
  void initState() {
    super.initState();
    _loadReports();
    _refresh = Timer.periodic(_refreshEvery, (_) => _loadReports());
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  Future<void> _loadReports() async {
    final reports = await widget.reports.latest();
    if (!mounted) return;
    setState(() {
      _reportsFailed = reports == null;
      // Old reports are dropped when the service fails: better unknown than stale.
      _checkpoints = reports == null ? nablusCheckpoints : withReports(reports);
    });
  }

  void _clearRoutes() {
    _request++;
    _trips = null;
    _path = null;
    _selectedId = null;
    _searching = false;
    _locating = false;
  }

  void _setPosition(GeoPoint position) => setState(() {
    _position = position;
    _picking = false;
    _locating = false;
    _clearRoutes();
  });

  Future<GeoPoint?> _locate() async {
    final request = ++_request;
    setState(() {
      _locating = true;
      _searching = false;
    });
    final position = await widget.location.current();
    // The user may have set the position on the map while we were waiting.
    if (!mounted || request != _request) return null;
    setState(() => _locating = false);
    if (position == null) {
      _say(
        context.tr(
          'تعذّر تحديد موقعك. اسمح للمتصفح بالوصول إلى الموقع، أو حدّده يدويًا على الخريطة.',
          'Could not read your location. Allow location access, or set it on the map.',
        ),
      );
    } else {
      _setPosition(position);
    }
    return position;
  }

  void _say(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  static GeoPoint _point(PharmacyProfile p) =>
      (latitude: p.latitude!, longitude: p.longitude!);

  Future<void> _findNearest(List<PharmacyProfile> located) async {
    final from = _position ?? await _locate();
    if (from == null || !mounted) return;
    // The service takes a limited number of places: keep the closest ones.
    final candidates = [...located]
      ..sort(
        (a, b) =>
            distanceKm(from, _point(a)).compareTo(distanceKm(from, _point(b))),
      );
    final asked = candidates.take(OsrmRoutingService.maxDestinations).toList();
    final request = ++_request;
    setState(() => _searching = true);
    final trips = await widget.routing.trips(from, asked.map(_point).toList());
    if (!mounted || request != _request) return;
    final found = <int, RoadTrip>{
      if (trips != null)
        for (var i = 0; i < asked.length; i++)
          if (trips[i] != null) asked[i].id: trips[i]!,
    };
    if (found.isEmpty) {
      setState(() => _searching = false);
      _say(
        context.tr(
          'تعذّر حساب مسافة الطرق الآن. الترتيب حسب الخط المستقيم.',
          'Road distances are unavailable right now. Ordered by straight line.',
        ),
      );
      return;
    }
    final nearest = asked
        .where((p) => found.containsKey(p.id))
        .reduce((a, b) => found[a.id]!.km <= found[b.id]!.km ? a : b);
    setState(() {
      _searching = false;
      _trips = found;
    });
    await _select(nearest);
  }

  Future<void> _select(PharmacyProfile pharmacy) async {
    final from = _position;
    final request = ++_request;
    setState(() {
      _selectedId = pharmacy.id;
      _path = null;
      _searching = false;
    });
    if (from == null) return;
    final path = await widget.routing.path(from, _point(pharmacy));
    if (!mounted || request != _request) return;
    setState(() => _path = path);
  }

  double? _distanceTo(PharmacyProfile pharmacy) {
    final from = _position;
    final latitude = pharmacy.latitude;
    final longitude = pharmacy.longitude;
    if (from == null || latitude == null || longitude == null) return null;
    return distanceKm(from, (latitude: latitude, longitude: longitude));
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('خريطة الصيدليات', 'Pharmacy map'),
    selectedIndex: 2,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('خريطة الصيدليات', 'Pharmacy map'),
          subtitle: context.tr(
            'اضغط على رقم في الخريطة لمعرفة الصيدلية.',
            'Tap a number on the map to see which pharmacy it is.',
          ),
        ),
        AsyncSection<List<PharmacyProfile>>(
          load: () => PharmaciesApi.list(),
          builder: (context, all, reload) => _content(context, all),
        ),
      ],
    ),
  );

  Widget _content(BuildContext context, List<PharmacyProfile> all) {
    final areas = {for (final p in all) p.area}.toList()..sort();
    final inArea = all.where((p) => _area == null || p.area == _area).toList();
    final located = inArea
        .where((p) => p.latitude != null && p.longitude != null)
        .toList();
    final trips = _trips;
    if (trips != null) {
      // Places no road reaches go last.
      located.sort(
        (a, b) => (trips[a.id]?.km ?? double.infinity).compareTo(
          trips[b.id]?.km ?? double.infinity,
        ),
      );
    } else if (_position != null) {
      located.sort((a, b) => _distanceTo(a)!.compareTo(_distanceTo(b)!));
    }
    final unlocated = inArea.length - located.length;
    final selected = located.where((p) => p.id == _selectedId).firstOrNull;
    final secondary = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: ShifaColors.textSecondary);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: ShifaSpacing.xs,
          runSpacing: ShifaSpacing.xs,
          children: [
            for (final area in <String?>[null, ...areas])
              ChoiceChip(
                label: Text(area ?? context.tr('كل المناطق', 'All areas')),
                selected: _area == area,
                selectedColor: ShifaColors.selectedSurface,
                showCheckmark: false,
                onSelected: (_) => setState(() {
                  _area = area;
                  _clearRoutes();
                }),
              ),
            ActionChip(
              avatar: _locating
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded, size: 18),
              label: Text(context.tr('حدّد موقعي', 'Use my location')),
              onPressed: _locating ? null : _locate,
            ),
            FilterChip(
              avatar: const Icon(Icons.touch_app_outlined, size: 18),
              label: Text(context.tr('حدّده على الخريطة', 'Set it on the map')),
              selected: _picking,
              selectedColor: ShifaColors.selectedSurface,
              onSelected: (value) => setState(() => _picking = value),
            ),
          ],
        ),
        const SizedBox(height: ShifaSpacing.sm),
        FilledButton.icon(
          onPressed: located.isEmpty || _searching || _locating
              ? null
              : () => _findNearest(located),
          icon: _searching
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.directions_rounded),
          label: Text(
            context.tr('أقرب صيدلية بالطريق', 'Nearest pharmacy by road'),
          ),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        if (_picking) ...[
          Text(
            context.tr(
              'اضغط على مكانك في الخريطة.',
              'Tap where you are on the map.',
            ),
            style: secondary,
          ),
          const SizedBox(height: ShifaSpacing.sm),
        ],
        if (_position != null) ...[
          Text(
            _trips != null
                ? context.tr(
                    'الرقم 1 هو الأقرب بالسيارة. الحساب لا يعرف حالة الحواجز أو إغلاقات الطرق.',
                    'Number 1 is the nearest by car. The route does not know whether checkpoints or roads are open.',
                  )
                : context.tr(
                    'الرقم 1 هو الأقرب. المسافة تقريبية بخط مستقيم، ولا تحسب الطرق أو الحواجز.',
                    'Number 1 is the nearest. Distances are straight-line estimates and ignore roads and checkpoints.',
                  ),
            style: secondary,
          ),
          const SizedBox(height: ShifaSpacing.sm),
        ],
        if (located.isEmpty)
          EmptyState(
            icon: Icons.location_off_outlined,
            title: context.tr(
              'لا توجد صيدليات لها موقع على الخريطة هنا.',
              'No pharmacy here has published a location.',
            ),
          )
        else ...[
          _map(located),
          const SizedBox(height: ShifaSpacing.sm),
          ..._checkpointNotes(context, secondary),
          if (selected != null)
            _tile(context, selected, located.indexOf(selected) + 1, true),
          for (var i = 0; i < located.length; i++)
            if (located[i].id != selected?.id)
              _tile(context, located[i], i + 1, false),
        ],
        if (unlocated > 0)
          Text(
            context.tr(
              'صيدليات بلا موقع منشور (غير ظاهرة على الخريطة): $unlocated',
              'Pharmacies without a published location (not on the map): $unlocated',
            ),
            style: secondary,
          ),
      ],
    );
  }

  String _stateLabel(BuildContext context, Checkpoint checkpoint) {
    if (checkpoint.fromRayeh &&
        (checkpoint.entering != null || checkpoint.leaving != null)) {
      final entering = checkpoint.entering;
      final leaving = checkpoint.leaving;
      final text = entering == leaving || leaving == null
          ? entering!
          : entering == null
          ? leaving
          : context.tr(
              'الدخول $entering، الخروج $leaving',
              'in: $entering, out: $leaving',
            );
      return '$text · ${context.tr('رايح وين؟', 'Aween Rayeh')}';
    }
    final state = switch (checkpoint.state) {
      RoadState.open => context.tr('مفتوح', 'open'),
      RoadState.congested => context.tr('أزمة', 'congested'),
      RoadState.closed => context.tr('مغلق', 'closed'),
      RoadState.unknown => context.tr('الحالة غير معروفة', 'status unknown'),
    };
    final age = checkpoint.ageMinutes;
    if (checkpoint.state == RoadState.unknown || age == null) return state;
    final ago = age < 60
        ? context.tr('قبل $age دقيقة', '$age min ago')
        : context.tr('قبل ${age ~/ 60} ساعة', '${age ~/ 60} h ago');
    return '$state، ${context.tr('بلاغ', 'reported')} $ago';
  }

  static Color _stateColor(RoadState state) => switch (state) {
    RoadState.open => ShifaColors.success,
    RoadState.congested => Colors.orange.shade800,
    RoadState.closed => ShifaColors.error,
    RoadState.unknown => ShifaColors.textSecondary,
  };

  List<Widget> _checkpointNotes(BuildContext context, TextStyle? secondary) {
    final path = _path;
    final onRoute = path == null
        ? <Checkpoint>[]
        : checkpointsAlong(path, checkpoints: _checkpoints);
    // Open checkpoints are on the map; the list keeps the ones that slow a trip down.
    final reported =
        _checkpoints
            .where(
              (c) =>
                  c.state == RoadState.closed || c.state == RoadState.congested,
            )
            .toList()
          // Closed first, then crowded, then open; newest first within each.
          ..sort((a, b) {
            final byState = b.state.index.compareTo(a.state.index);
            return byState != 0
                ? byState
                : (a.ageMinutes ?? 0).compareTo(b.ageMinutes ?? 0);
          });
    String describe(Checkpoint c) =>
        '${context.tr(c.arabicName, c.englishName)} (${_stateLabel(context, c)})';

    return [
      if (onRoute.isNotEmpty)
        SectionCard(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.warning_amber_rounded,
              color: ShifaColors.error,
            ),
            title: Text(
              context.tr(
                'الطريق المرسوم يمرّ من: ${onRoute.map(describe).join('، ')}',
                'The route shown passes: ${onRoute.map(describe).join(', ')}',
              ),
            ),
            subtitle: Text(
              context.tr(
                'البلاغات قد تكون قديمة أو خاطئة. تأكد قبل أن تخرج، أو اتصل بالصيدلية للتوصيل.',
                'Reports can be old or wrong. Check before leaving, or ask about delivery.',
              ),
            ),
          ),
        ),
      if (reported.isNotEmpty)
        SectionCard(
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            shape: const Border(),
            title: Text(
              context.tr(
                'حواجز مغلقة أو فيها أزمة (${reported.length})',
                'Closed or congested checkpoints (${reported.length})',
              ),
            ),
            children: [
              for (final c in reported)
                ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.warning_rounded,
                    color: _stateColor(c.state),
                  ),
                  title: Text(context.tr(c.arabicName, c.englishName)),
                  subtitle: Text(_stateLabel(context, c)),
                ),
            ],
          ),
        ),
      Text(
        context.tr(
          'المثلثات: أحمر مغلق، برتقالي أزمة، أخضر مفتوح، رمادي غير معروف.',
          'Triangles: red closed, orange congested, green open, grey unknown.',
        ),
        style: secondary,
      ),
      Text(
        _reportsFailed
            ? context.tr(
                'تعذّر جلب حالة الحواجز الآن.',
                'Checkpoint reports are unavailable right now.',
              )
            : context.tr(
                'البيانات: تطبيق رايح وين؟، وبيانات فلسطين (Palestine Data) من بلاغات قنوات عامة · تتحدّث كل دقيقتين. قد تكون البلاغات قديمة أو خاطئة.',
                'Data: the Aween Rayeh app, and Palestine Data from public channel reports · refreshed every 2 minutes. Reports can be old or wrong.',
              ),
        style: secondary,
      ),
      const SizedBox(height: ShifaSpacing.xs),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: OutlinedButton.icon(
          onPressed: () =>
              Navigator.of(context).pushNamed(AppRoutes.patientCheckpoints),
          icon: const Icon(Icons.traffic_outlined, size: 18),
          label: Text(
            context.tr(
              'حالة كل الحواجز من رايح وين؟',
              'All checkpoints from Aween Rayeh',
            ),
          ),
        ),
      ),
      const SizedBox(height: ShifaSpacing.sm),
    ];
  }

  Widget _map(List<PharmacyProfile> located) {
    final user = _position;
    final path = _path;
    // With a route drawn, the camera shows the route; otherwise every place.
    final points = path != null && path.length > 1
        ? [for (final p in path) LatLng(p.latitude, p.longitude)]
        : [
            for (final p in located) LatLng(p.latitude!, p.longitude!),
            if (user != null) LatLng(user.latitude, user.longitude),
          ];
    return ClipRRect(
      borderRadius: BorderRadius.circular(ShifaRadii.card),
      child: SizedBox(
        height: 380,
        child: FlutterMap(
          // A new key moves the camera when the shown places change.
          key: ValueKey(
            '$_area-${user?.latitude}-${user?.longitude}-'
            '${path == null ? '' : _selectedId}',
          ),
          options: MapOptions(
            onTap: (_, point) {
              if (_picking) {
                _setPosition((
                  latitude: point.latitude,
                  longitude: point.longitude,
                ));
              }
            },
            initialCameraFit: CameraFit.coordinates(
              coordinates: points,
              padding: const EdgeInsets.all(48),
              maxZoom: 16,
            ),
          ),
          children: [
            if (widget.loadTiles)
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.shifa_app',
              ),
            if (path != null && path.length > 1)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: points,
                    strokeWidth: 5,
                    color: ShifaColors.info,
                  ),
                ],
              ),
            // Markers shrink as the map zooms out, so a whole city or the West Bank stays
            // readable; numbers show only when there is room for them.
            Builder(
              builder: (context) {
                final zoom = MapCamera.of(context).zoom;
                final pin = zoom >= 13 ? 30.0 : (zoom >= 11 ? 20.0 : 12.0);
                final sign = zoom >= 13 ? 28.0 : (zoom >= 11 ? 20.0 : 14.0);
                return MarkerLayer(
                  markers: [
                    for (final checkpoint in _checkpoints)
                      Marker(
                        point: LatLng(
                          checkpoint.position.latitude,
                          checkpoint.position.longitude,
                        ),
                        width: sign + 2,
                        height: sign + 2,
                        child: Tooltip(
                          triggerMode: TooltipTriggerMode.tap,
                          message:
                              '${context.tr(checkpoint.arabicName, checkpoint.englishName)}: '
                              '${_stateLabel(context, checkpoint)}',
                          child: Icon(
                            Icons.warning_rounded,
                            size: sign,
                            color: _stateColor(checkpoint.state),
                          ),
                        ),
                      ),
                    if (user != null)
                      Marker(
                        point: LatLng(user.latitude, user.longitude),
                        width: 36,
                        height: 36,
                        child: Icon(
                          Icons.person_pin_circle_rounded,
                          size: 36,
                          color: ShifaColors.info,
                        ),
                      ),
                    for (var i = 0; i < located.length; i++)
                      Marker(
                        point: LatLng(
                          located[i].latitude!,
                          located[i].longitude!,
                        ),
                        width: located[i].id == _selectedId ? 30 : pin,
                        height: located[i].id == _selectedId ? 30 : pin,
                        child: GestureDetector(
                          key: ValueKey('marker-${located[i].id}'),
                          onTap: () => _select(located[i]),
                          child: _Number(
                            i + 1,
                            selected: located[i].id == _selectedId,
                            showNumber:
                                pin >= 20 || located[i].id == _selectedId,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            SimpleAttributionLayer(
              builder: (_) => const Text('© OpenStreetMap contributors'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    PharmacyProfile pharmacy,
    int number,
    bool selected,
  ) {
    final distance = _distanceTo(pharmacy);
    final details = [
      pharmacy.address ?? pharmacy.area,
      if (_trips?[pharmacy.id] case final trip?)
        context.tr(
          '${trip.km.toStringAsFixed(1)} كم بالطريق · حوالي ${trip.minutes.ceil()} دقيقة بالسيارة',
          '${trip.km.toStringAsFixed(1)} km by road · about ${trip.minutes.ceil()} min by car',
        )
      else if (distance != null)
        context.tr(
          'على بعد ${distance.toStringAsFixed(1)} كم',
          '${distance.toStringAsFixed(1)} km away',
        ),
      if (pharmacy.openNow != null)
        pharmacy.openNow!
            ? context.tr('مفتوحة الآن', 'Open now')
            : context.tr('مغلقة الآن', 'Closed now'),
    ];
    return SectionCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        selected: selected,
        selectedTileColor: ShifaColors.selectedSurface,
        leading: SizedBox.square(
          dimension: 32,
          child: _Number(number, selected: selected),
        ),
        title: Text(pharmacy.name),
        subtitle: Text(details.join(' · ')),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.of(context)
            .pushNamed(AppRoutes.patientPharmacyDetail, arguments: pharmacy.id),
      ),
    );
  }
}

class _Number extends StatelessWidget {
  const _Number(this.number, {required this.selected, this.showNumber = true});

  final int number;
  final bool selected;

  /// False on a zoomed-out map, where the marker is a small dot.
  final bool showNumber;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: selected ? ShifaColors.primaryDark : ShifaColors.primary,
      shape: BoxShape.circle,
      border: Border.all(
        color: Colors.white,
        width: selected ? 4 : (showNumber ? 2 : 1.5),
      ),
    ),
    child: !showNumber
        ? null
        : Center(
            child: FittedBox(
              child: Text(
                '$number',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
          ),
  );
}
