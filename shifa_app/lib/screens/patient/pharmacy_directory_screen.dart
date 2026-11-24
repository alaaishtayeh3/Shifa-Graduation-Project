import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/pharmacy_profile.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

class PharmacyDirectoryScreen extends StatefulWidget {
  const PharmacyDirectoryScreen({super.key});

  @override
  State<PharmacyDirectoryScreen> createState() =>
      _PharmacyDirectoryScreenState();
}

class _PharmacyDirectoryScreenState extends State<PharmacyDirectoryScreen> {
  final _loader = GlobalKey<AsyncPageState<List<PharmacyProfile>>>();
  String? _area;
  bool _deliveryOnly = false;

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
                      (!_deliveryOnly || p.deliveryAvailable),
                )
                .toList();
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
                        ],
                      ),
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
                            'غيّر المنطقة أو أوقف تصفية التوصيل.',
                            'Change the area or turn off the delivery filter.',
                          ),
                    actionLabel: all.isEmpty
                        ? context.tr('إعادة المحاولة', 'Retry')
                        : context.tr('مسح التصفية', 'Clear filters'),
                    onAction: all.isEmpty
                        ? () => _loader.currentState?.reload()
                        : () => setState(() {
                            _area = null;
                            _deliveryOnly = false;
                          }),
                  ),
                for (final pharmacy in shown) _PharmacyTile(pharmacy: pharmacy),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _PharmacyTile extends StatelessWidget {
  const _PharmacyTile({required this.pharmacy});

  final PharmacyProfile pharmacy;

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
              child: const Icon(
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
            const SizedBox(width: ShifaSpacing.xs),
            Icon(Icons.chevron_right_rounded, color: ShifaColors.primary),
          ],
        ),
      ),
    ),
  );
}
