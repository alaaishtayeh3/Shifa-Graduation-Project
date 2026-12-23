import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/medicine.dart';
import '../../services/api_client.dart';
import '../../services/cart_store.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/medicine_alternatives.dart';
import '../../widgets/medicine_watch_button.dart';
import '../../widgets/navigation/patient_shell.dart';
import '../../widgets/visuals.dart';

/// Catalog details are passed from the live medicine search; offers are loaded from the API.
class MedicineDetailScreen extends StatelessWidget {
  const MedicineDetailScreen({super.key, required this.medicine});

  final Medicine medicine;

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('تفاصيل الدواء', 'Medicine details'),
    selectedIndex: 1,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(
                top: 2,
                bottom: ShifaSpacing.md,
                end: ShifaSpacing.sm,
              ),
              child: CategoryThumb(category: medicine.category, size: 60),
            ),
            Expanded(
              child: PageHeading(
                title: medicine.name,
                subtitle: context.tr(
                  'المعلومات المتاحة في كتالوج شفاء.',
                  'Information available in the Shifa catalog.',
                ),
              ),
            ),
          ],
        ),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InfoRow(
                label: context.tr('المادة الفعالة', 'Active ingredient'),
                value: medicine.genericName,
              ),
              _InfoRow(
                label: context.tr('التركيز', 'Strength'),
                value: medicine.strength,
              ),
              _InfoRow(
                label: context.tr('الفئة', 'Category'),
                value: medicine.category,
              ),
              const SizedBox(height: 8),
              StatusChip(
                label: medicine.requiresPrescription
                    ? context.tr('يتطلب وصفة طبية', 'Prescription required')
                    : context.tr('لا يتطلب وصفة', 'No prescription required'),
                color: medicine.requiresPrescription
                    ? ShifaColors.warning
                    : ShifaColors.success,
              ),
              const SizedBox(height: ShifaSpacing.sm),
              Text(
                context.tr(
                  'تحقّق من تعليمات العبوة واستشر الصيدلي. الأدوية التي تتطلب وصفة تحتاج مراجعة الصيدلي قبل صرفها.',
                  'Check the package instructions and ask a pharmacist. Prescription medicines need pharmacist review before dispensing.',
                ),
                style: TextStyle(color: shifaMuted, height: 1.5),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => Navigator.of(context)
                    .pushNamed(AppRoutes.patientAssistant, arguments: medicine),
                icon: const Icon(Icons.info_outline_rounded),
                label: Text(
                  context.tr(
                    'معلومات من النشرة الرسمية',
                    'Official label information',
                  ),
                ),
              ),
            ],
          ),
        ),
        PageHeading(
          title: context.tr('الصيدليات والأسعار', 'Pharmacies and prices'),
          subtitle: context.tr(
            'العروض والتوفر حسب بيانات الصيدليات.',
            'Offers and availability reported by pharmacies.',
          ),
        ),
        AsyncSection<List<_MedicineOfferData>>(
          key: ValueKey('medicine-offers-${medicine.id}'),
          load: () async =>
              (await ApiClient.fetchOfferRows(medicine.id))
                  .map(_MedicineOfferData.fromJson)
                  .toList(),
          errorBuilder: (context, error, reload) => SectionCard(
            child: Column(
              children: [
                Text(
                  context.tr(
                    'تعذر تحميل عروض الصيدليات. تحقق من اتصالك ثم حاول مرة أخرى.',
                    'Could not load pharmacy offers. Check your connection and retry.',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: reload,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(context.tr('إعادة المحاولة', 'Retry')),
                ),
              ],
            ),
          ),
          builder: (context, offers, reload) {
            if (offers.isEmpty) {
              return Column(
                children: [
                  SectionCard(
                    child: Text(
                      context.tr(
                        'لا توجد عروض لهذا الدواء حاليًا.',
                        'No offers for this medicine right now.',
                      ),
                    ),
                  ),
                  MedicineWatchButton(medicineId: medicine.id),
                ],
              );
            }
            // The cheapest offer that can actually be bought gets a badge.
            final buyable = offers.where((o) => o.canAddToCart && o.price != null);
            final cheapest = buyable.length > 1
                ? buyable.reduce((a, b) => a.price! <= b.price! ? a : b)
                : null;
            return Column(
              children: [
                if (buyable.isEmpty) MedicineWatchButton(medicineId: medicine.id),
                for (final offer in offers)
                  _MedicineOfferCard(
                    offer: offer,
                    isCheapest: identical(offer, cheapest),
                    onAdd: () {
                      if (!offer.canAddToCart) return;
                      CartStore.instance.addOrIncrement(
                        medicine: medicine,
                        offer: offer.toCartOffer(),
                      );
                      showMessage(
                        context,
                        context.tr(
                          'تمت إضافة الدواء إلى السلة.',
                          'Medicine added to cart.',
                        ),
                      );
                    },
                  ),
              ],
            );
          },
        ),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(
            context,
          ).pushNamed(AppRoutes.patientMedicineComparison, arguments: medicine),
          icon: const Icon(Icons.compare_arrows_rounded),
          label: Text(context.tr('مقارنة جميع العروض', 'Compare all offers')),
        ),
        MedicineAlternatives(medicine: medicine),
      ],
    ),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(bottom: ShifaSpacing.sm),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final valueText = Text(
          value,
          style: TextStyle(
            color: ShifaColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        );
        if (constraints.maxWidth < ShifaBreakpoints.compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(color: ShifaColors.textSecondary)),
              const SizedBox(height: ShifaSpacing.xxs),
              valueText,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 150,
              child: Text(
                label,
                style: TextStyle(color: ShifaColors.textSecondary),
              ),
            ),
            Expanded(child: valueText),
          ],
        );
      },
    ),
  );
}

class _MedicineOfferCard extends StatelessWidget {
  const _MedicineOfferCard({
    required this.offer,
    required this.onAdd,
    this.isCheapest = false,
  });

  final _MedicineOfferData offer;
  final VoidCallback onAdd;
  final bool isCheapest;

  @override
  Widget build(BuildContext context) => SectionCard(
    padding: const EdgeInsets.all(ShifaSpacing.md),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < ShifaBreakpoints.compact;
        final pharmacy = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: ShifaColors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.local_pharmacy_outlined,
                color: ShifaColors.primaryDark,
              ),
            ),
            const SizedBox(width: ShifaSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    offer.pharmacyName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: ShifaColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: ShifaSpacing.xxs),
                  Text(
                    offer.area,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: ShifaColors.textSecondary),
                  ),
                  const SizedBox(height: ShifaSpacing.xs),
                  Wrap(
                    spacing: ShifaSpacing.xs,
                    runSpacing: ShifaSpacing.xs,
                    children: [
                      StatusChip(
                        label: offer.available == null
                            ? context.tr('التوفر غير معروف', 'Availability unknown')
                            : offer.available!
                            ? context.tr('متوفر', 'Available')
                            : context.tr('غير متوفر', 'Unavailable'),
                        color: offer.available == null
                            ? ShifaColors.warning
                            : offer.available!
                            ? ShifaColors.success
                            : ShifaColors.error,
                      ),
                      if (isCheapest)
                        StatusChip(
                          label: context.tr('الأرخص', 'Cheapest'),
                          color: ShifaColors.info,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
        final actions = Row(
          children: [
            Expanded(
              child: Text(
                offer.price == null
                    ? context.tr('السعر غير معروف', 'Price unknown')
                    : '${offer.price!.toStringAsFixed(2)} ₪',
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: ShifaColors.primaryDark,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: ShifaSpacing.xs),
            IconButton.filledTonal(
              style: IconButton.styleFrom(
                minimumSize: const Size.square(ShifaSizes.touchTarget),
              ),
              tooltip: offer.available == null
                  ? context.tr('التوفر غير معروف', 'Availability unknown')
                  : offer.price == null
                  ? context.tr('السعر غير معروف', 'Price unknown')
                  : context.tr('أضف إلى السلة', 'Add to cart'),
              onPressed: offer.canAddToCart ? onAdd : null,
              icon: const Icon(Icons.add_shopping_cart_rounded),
            ),
          ],
        );
        return compact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  pharmacy,
                  const SizedBox(height: ShifaSpacing.md),
                  actions,
                ],
              )
            : Row(
                children: [
                  Expanded(child: pharmacy),
                  const SizedBox(width: ShifaSpacing.md),
                  SizedBox(width: 190, child: actions),
                ],
              );
      },
    ),
  );
}

class _MedicineOfferData {
  const _MedicineOfferData({
    required this.pharmacyId,
    required this.pharmacyName,
    required this.area,
    required this.price,
    required this.available,
  });

  factory _MedicineOfferData.fromJson(Map<String, dynamic> json) =>
      _MedicineOfferData(
        pharmacyId: ((json['pharmacyId'] ?? json['id']) as num?)?.toInt(),
        pharmacyName: (json['pharmacyName'] ?? json['name']) as String,
        area: json['area'] as String,
        price: json['price'] is num ? (json['price'] as num).toDouble() : null,
        available: json['available'] is bool ? json['available'] as bool : null,
      );

  final int? pharmacyId;
  final String pharmacyName;
  final String area;
  final double? price;
  final bool? available;

  bool get canAddToCart => available == true && price != null;

  PharmacyOffer toCartOffer() => PharmacyOffer(
    pharmacyId: pharmacyId,
    pharmacyName: pharmacyName,
    area: area,
    price: price!,
    available: true,
  );
}
