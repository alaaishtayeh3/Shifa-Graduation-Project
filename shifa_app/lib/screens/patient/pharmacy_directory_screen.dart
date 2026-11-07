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
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(context.tr('كل المناطق', 'All areas')),
                      selected: _area == null,
                      onSelected: (_) => setState(() => _area = null),
                    ),
                    for (final area in areas)
                      ChoiceChip(
                        label: Text(area),
                        selected: _area == area,
                        onSelected: (_) => setState(() => _area = area),
                      ),
                    FilterChip(
                      avatar: const Icon(
                        Icons.delivery_dining_outlined,
                        size: 18,
                      ),
                      label: Text(context.tr('يوصّل فقط', 'Delivers')),
                      selected: _deliveryOnly,
                      onSelected: (value) =>
                          setState(() => _deliveryOnly = value),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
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
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 12),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xFFE9F0EC)),
    ),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      onTap: () => Navigator.of(context)
          .pushNamed(AppRoutes.patientPharmacyDetail, arguments: pharmacy.id),
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFFEAF6F0),
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Icon(Icons.local_pharmacy_outlined, color: shifaGreen),
      ),
      title: Text(
        pharmacy.name,
        style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w700),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Wrap(
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              context.tr('المنطقة: ${pharmacy.area}', 'Area: ${pharmacy.area}'),
              style: const TextStyle(color: shifaMuted),
            ),
            if (pharmacy.openNow != null)
              StatusChip(
                label: pharmacy.openNow!
                    ? context.tr('مفتوحة الآن', 'Open now')
                    : context.tr('مغلقة الآن', 'Closed now'),
                color: pharmacy.openNow!
                    ? const Color(0xFF116B4A)
                    : const Color(0xFFB3463A),
              ),
            if (pharmacy.deliveryAvailable)
              StatusChip(
                label: context.tr('توصيل', 'Delivery'),
                color: const Color(0xFF2F6F9B),
              ),
            if (pharmacy.ratingCount > 0)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.star_rounded,
                    size: 16,
                    color: Color(0xFFE0A526),
                  ),
                  Text(
                    ' ${pharmacy.averageRating?.toStringAsFixed(1)} (${pharmacy.ratingCount})',
                    style: const TextStyle(color: shifaMuted, fontSize: 12.5),
                  ),
                ],
              ),
          ],
        ),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, color: shifaGreen),
    ),
  );
}
