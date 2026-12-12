import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/pharmacy_catalog.dart';
import '../../models/pharmacy_profile.dart';
import '../../services/favorites_store.dart';
import '../../services/location_service.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// Lets "الأمل" be found by typing "الامل", whatever the letter case.
String _searchKey(String text) => text
    .toLowerCase()
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .trim();

class PharmacyDirectoryScreen extends StatefulWidget {
  const PharmacyDirectoryScreen({
    super.key,
    this.location = const DeviceLocationService(),
  });

  final LocationService location;

  @override
  State<PharmacyDirectoryScreen> createState() =>
      _PharmacyDirectoryScreenState();
}

class _PharmacyDirectoryScreenState extends State<PharmacyDirectoryScreen> {
  final _loader = GlobalKey<AsyncPageState<List<PharmacyProfile>>>();
  String? _area;
  bool _deliveryOnly = false;
  bool _openOnly = false;
  bool _favoritesOnly = false;
  final _search = TextEditingController();
  final Set<String> _wanted = {};

  @override
  void initState() {
    super.initState();
    FavoritesStore.instance.addListener(_refresh);
  }

  @override
  void dispose() {
    FavoritesStore.instance.removeListener(_refresh);
    _search.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  /// Set while the list is ordered by distance from the user.
  GeoPoint? _position;
  bool _locating = false;

  Future<void> _toggleNearest(bool value) async {
    if (!value) {
      setState(() => _position = null);
      return;
    }
    setState(() => _locating = true);
    final position = await widget.location.current();
    if (!mounted) return;
    setState(() {
      _locating = false;
      _position = position;
    });
    if (position == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'تعذّر تحديد موقعك. اسمح للتطبيق بالوصول إلى الموقع وحاول مرة أخرى.',
              'Could not read your location. Allow location access and try again.',
            ),
          ),
        ),
      );
    }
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
    title: context.tr('دليل الصيدليات', 'Pharmacy directory'),
    selectedIndex: 2,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('دليل الصيدليات', 'Pharmacy directory'),
          subtitle: context.tr(
            'الصيدليات المسجلة في شفاء، مع ساعات العمل والتوصيل والتقييمات.',
            'Pharmacies on Shifa, with opening hours, delivery and ratings.',
          ),
        ),
        AsyncSection<List<PharmacyProfile>>(
          key: _loader,
          load: () => PharmaciesApi.list(),
          builder: (context, all, reload) {
            final areas = {for (final p in all) p.area}.toList()..sort();
            final shown = all
                .where(
                  (p) =>
                      (_area == null || p.area == _area) &&
                      (!_deliveryOnly || p.deliveryAvailable) &&
                      (!_openOnly || p.openNow == true) &&
                      (!_favoritesOnly ||
                          FavoritesStore.instance.hasPharmacy(p.id)) &&
                      _wanted.every(p.services.contains) &&
                      _searchKey(p.name).contains(_searchKey(_search.text)),
                )
                .toList();
            if (_position != null) {
              // Pharmacies that have not published a location go last.
              shown.sort(
                (a, b) => (_distanceTo(a) ?? double.infinity).compareTo(
                  _distanceTo(b) ?? double.infinity,
                ),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionCard(
                  padding: const EdgeInsets.all(ShifaSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        context.tr('تصفية الصيدليات', 'Filter pharmacies'),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: ShifaColors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: ShifaSpacing.sm),
                      TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search_rounded),
                          labelText: context.tr(
                            'ابحث باسم الصيدلية',
                            'Search by pharmacy name',
                          ),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: ShifaSpacing.sm),
                      Wrap(
                        spacing: ShifaSpacing.xs,
                        runSpacing: ShifaSpacing.xs,
                        children: [
                          ChoiceChip(
                            label: Text(context.tr('كل المناطق', 'All areas')),
                            selected: _area == null,
                            selectedColor: ShifaColors.selectedSurface,
                            showCheckmark: false,
                            onSelected: (_) => setState(() => _area = null),
                          ),
                          for (final area in areas)
                            ChoiceChip(
                              label: Text(area),
                              selected: _area == area,
                              selectedColor: ShifaColors.selectedSurface,
                              showCheckmark: false,
                              onSelected: (_) => setState(() => _area = area),
                            ),
                          FilterChip(
                            avatar: const Icon(
                              Icons.delivery_dining_outlined,
                              size: 18,
                            ),
                            label: Text(context.tr('يوصّل فقط', 'Delivers')),
                            selected: _deliveryOnly,
                            selectedColor: ShifaColors.selectedSurface,
                            onSelected: (value) =>
                                setState(() => _deliveryOnly = value),
                          ),
                          FilterChip(
                            avatar: const Icon(
                              Icons.schedule_outlined,
                              size: 18,
                            ),
                            label: Text(
                              context.tr('المفتوحة فقط', 'Open only'),
                            ),
                            selected: _openOnly,
                            selectedColor: ShifaColors.selectedSurface,
                            onSelected: (value) =>
                                setState(() => _openOnly = value),
                          ),
                          FilterChip(
                            avatar: _locating
                                ? const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.near_me_outlined, size: 18),
                            label: Text(
                              context.tr('الأقرب إليّ', 'Nearest to me'),
                            ),
                            selected: _position != null,
                            selectedColor: ShifaColors.selectedSurface,
                            onSelected: _locating ? null : _toggleNearest,
                          ),
                        ],
                      ),
                      const SizedBox(height: ShifaSpacing.sm),
                      Wrap(
                        spacing: ShifaSpacing.xs,
                        runSpacing: ShifaSpacing.xs,
                        children: [
                          FilterChip(
                            avatar: const Icon(Icons.star_outline, size: 18),
                            label: Text(context.tr('المفضلة', 'Favorites')),
                            selected: _favoritesOnly,
                            selectedColor: ShifaColors.selectedSurface,
                            onSelected: (value) =>
                                setState(() => _favoritesOnly = value),
                          ),
                          // Enabled once some pharmacy publishes the service.
                          for (final MapEntry(:key, value: name)
                              in pharmacyServices.entries)
                            FilterChip(
                              label: Text(context.tr(name.$1, name.$2)),
                              selected: _wanted.contains(key),
                              onSelected:
                                  all.any((p) => p.services.contains(key))
                                  ? (value) => setState(
                                      () => value
                                          ? _wanted.add(key)
                                          : _wanted.remove(key),
                                    )
                                  : null,
                            ),
                        ],
                      ),
                      if (all.every((p) => p.services.isEmpty))
                        Text(
                          context.tr(
                            'فلاتر الخدمات الباهتة تعمل عندما تنشر الصيدليات خدماتها.',
                            'The greyed service filters work once pharmacies publish services.',
                          ),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: ShifaColors.textSecondary),
                        ),
                      const SizedBox(height: ShifaSpacing.sm),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).pushNamed(
                          AppRoutes.patientPharmacyMap,
                          arguments: _area,
                        ),
                        icon: const Icon(Icons.map_outlined),
                        label: Text(
                          context.tr('عرض على الخريطة', 'Show on map'),
                        ),
                      ),
                      if (_position != null) ...[
                        const SizedBox(height: ShifaSpacing.sm),
                        Text(
                          context.tr(
                            'المسافة تقريبية بخط مستقيم، ولا تحسب الطرق أو الحواجز.',
                            'Distances are straight-line estimates and ignore roads and checkpoints.',
                          ),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: ShifaColors.textSecondary),
                        ),
                      ],
                    ],
                  ),
                ),
                if (shown.isEmpty)
                  EmptyState(
                    icon: Icons.local_pharmacy_outlined,
                    title: all.isEmpty
                        ? context.tr(
                            'لا توجد صيدليات مسجلة بعد.',
                            'No pharmacies are registered yet.',
                          )
                        : context.tr(
                            'لا توجد صيدليات مطابقة.',
                            'No pharmacies match.',
                          ),
                    message: all.isEmpty
                        ? null
                        : context.tr(
                            'غيّر المنطقة أو أوقف بعض خيارات التصفية.',
                            'Change the area or turn off some filters.',
                          ),
                    actionLabel: all.isEmpty
                        ? context.tr('إعادة المحاولة', 'Retry')
                        : context.tr('مسح التصفية', 'Clear filters'),
                    onAction: all.isEmpty
                        ? () => _loader.currentState?.reload()
                        : () => setState(() {
                            _area = null;
                            _deliveryOnly = false;
                            _openOnly = false;
                            _favoritesOnly = false;
                            _wanted.clear();
                            _search.clear();
                          }),
                  ),
                CardGrid(
                  children: [
                    for (final pharmacy in shown)
                      _PharmacyTile(
                        pharmacy: pharmacy,
                        distance: _distanceTo(pharmacy),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _PharmacyTile extends StatelessWidget {
  const _PharmacyTile({required this.pharmacy, this.distance});

  final PharmacyProfile pharmacy;

  /// Kilometres from the user, when the list is ordered by distance.
  final double? distance;

  @override
  Widget build(BuildContext context) => SectionCard(
    padding: EdgeInsets.zero,
    child: InkWell(
      borderRadius: BorderRadius.circular(ShifaRadii.card),
      onTap: () => Navigator.of(context)
          .pushNamed(AppRoutes.patientPharmacyDetail, arguments: pharmacy.id),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          ShifaSpacing.md,
          ShifaSpacing.md,
          ShifaSpacing.md,
          ShifaSpacing.md,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: ShifaSizes.touchTarget,
              height: ShifaSizes.touchTarget,
              decoration: BoxDecoration(
                color: ShifaColors.primaryContainer,
                borderRadius: BorderRadius.circular(ShifaRadii.control),
              ),
              child: Icon(
                Icons.local_pharmacy_outlined,
                color: ShifaColors.primaryDark,
              ),
            ),
            const SizedBox(width: ShifaSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pharmacy.name,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: ShifaColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: ShifaSpacing.xxs),
                  Text(
                    context.tr(
                      'المنطقة: ${pharmacy.area}',
                      'Area: ${pharmacy.area}',
                    ),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: ShifaColors.textSecondary),
                  ),
                  const SizedBox(height: ShifaSpacing.sm),
                  Wrap(
                    spacing: ShifaSpacing.xs,
                    runSpacing: ShifaSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (distance != null)
                        StatusChip(
                          label: context.tr(
                            'على بعد ${distance!.toStringAsFixed(1)} كم',
                            '${distance!.toStringAsFixed(1)} km away',
                          ),
                          color: ShifaColors.primaryDark,
                        ),
                      if (pharmacy.openNow != null)
                        StatusChip(
                          label: pharmacy.openNow!
                              ? context.tr('مفتوحة الآن', 'Open now')
                              : context.tr('مغلقة الآن', 'Closed now'),
                          color: pharmacy.openNow!
                              ? ShifaColors.success
                              : ShifaColors.error,
                        ),
                      if (pharmacy.deliveryAvailable)
                        StatusChip(
                          label: context.tr('توصيل متاح', 'Delivery available'),
                          color: ShifaColors.info,
                        ),
                      if (pharmacy.ratingCount > 0)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 18,
                              color: ShifaColors.rating,
                            ),
                            const SizedBox(width: ShifaSpacing.xxs),
                            Text(
                              '${pharmacy.averageRating?.toStringAsFixed(1)} (${pharmacy.ratingCount})',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: ShifaColors.textSecondary),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: context.tr('المفضلة', 'Favorite'),
              onPressed: () =>
                  FavoritesStore.instance.togglePharmacy(pharmacy.id),
              icon: Icon(
                FavoritesStore.instance.hasPharmacy(pharmacy.id)
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                color: ShifaColors.rating,
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: ShifaColors.primary),
          ],
        ),
      ),
    ),
  );
}
