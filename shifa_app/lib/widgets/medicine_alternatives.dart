import 'package:flutter/material.dart';

import '../app/app_routes.dart';
import '../l10n/app_locale.dart';
import '../models/medicine.dart';
import '../models/json_helpers.dart';
import '../services/patient_api.dart';
import '../theme_tokens.dart';
import 'common_widgets.dart';
import 'visuals.dart';

/// "Alternatives" for one medicine: the same active ingredient first (what is in stock,
/// cheapest first), then other ingredients of the same category with a clear caution.
/// It stays out of the way when the list cannot be loaded.
class MedicineAlternatives extends StatelessWidget {
  const MedicineAlternatives({super.key, required this.medicine});

  final Medicine medicine;

  @override
  Widget build(BuildContext context) => AsyncSection<
    ({List<MedicineAlternative> sameIngredient, List<MedicineAlternative> sameCategory})
  >(
    key: ValueKey('alternatives-${medicine.id}'),
    load: () => AlternativesApi.forMedicine(medicine.id),
    errorBuilder: (context, error, reload) => const SizedBox.shrink(),
    builder: (context, data, _) {
      final same = data.sameIngredient;
      final similar = data.sameCategory;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: ShifaSpacing.md),
          PageHeading(
            title: context.tr('بدائل الدواء', 'Alternatives'),
            subtitle: context.tr(
              'منتجات بنفس المادة الفعالة، المتوفر منها أولًا وبسعر أقل أولًا.',
              'Products with the same active ingredient, in-stock and cheapest first.',
            ),
          ),
          if (same.isEmpty && similar.isEmpty)
            SectionCard(
              child: Text(
                context.tr(
                  'لا توجد بدائل مسجلة لهذا الدواء حاليًا.',
                  'No alternatives are listed for this medicine yet.',
                ),
                style: TextStyle(color: ShifaColors.textSecondary),
              ),
            ),
          for (final item in same) _AlternativeTile(item: item),
          if (similar.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: ShifaSpacing.sm, bottom: ShifaSpacing.xs),
              child: Text(
                context.tr(
                  'أدوية بمادة فعالة مختلفة من نفس الفئة',
                  'Other ingredients in the same category',
                ),
                style: TextStyle(
                  color: ShifaColors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            SectionCard(
              color: ShifaColors.warningContainer,
              borderColor: ShifaColors.warning.withValues(alpha: 0.3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, color: ShifaColors.warning, size: 20),
                  const SizedBox(width: ShifaSpacing.sm),
                  Expanded(
                    child: Text(
                      context.tr(
                        'هذه ليست بدائل مباشرة. استشر الصيدلي أو الطبيب قبل استبدال دوائك بأي منها.',
                        'These are not direct substitutes. Ask your pharmacist or doctor before replacing your medicine with any of them.',
                      ),
                      style: TextStyle(color: ShifaColors.warning, fontSize: 12.5, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
            for (final item in similar) _AlternativeTile(item: item),
          ],
        ],
      );
    },
  );
}

class _AlternativeTile extends StatelessWidget {
  const _AlternativeTile({required this.item});

  final MedicineAlternative item;

  @override
  Widget build(BuildContext context) => SectionCard(
    margin: const EdgeInsets.only(bottom: ShifaSpacing.xs),
    onTap: () => Navigator.of(context).pushNamed(
      AppRoutes.patientMedicineDetail,
      arguments: item.toMedicine(),
    ),
    child: Row(
      children: [
        CategoryThumb(category: item.category, size: 46),
        const SizedBox(width: ShifaSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.name,
                style: TextStyle(
                  color: ShifaColors.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              Text(
                '${item.genericName} · ${item.strength}',
                style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12.5),
              ),
              const SizedBox(height: ShifaSpacing.xs),
              Wrap(
                spacing: ShifaSpacing.xs,
                runSpacing: ShifaSpacing.xs,
                children: [
                  item.inStock
                      ? StatusChip(
                          label: context.tr(
                            'متوفر في ${item.availableOffers} صيدلية · من ${shekel(item.lowestPrice ?? 0)}',
                            'In stock at ${item.availableOffers} pharmacies · from ${shekel(item.lowestPrice ?? 0)}',
                          ),
                          color: ShifaColors.success,
                        )
                      : StatusChip(
                          label: context.tr('غير متوفر حاليًا', 'Not available now'),
                          color: ShifaColors.textSecondary,
                        ),
                  if (item.requiresPrescription)
                    StatusChip(
                      label: context.tr('يتطلب وصفة', 'Prescription required'),
                      color: ShifaColors.warning,
                    ),
                ],
              ),
            ],
          ),
        ),
        Icon(
          Directionality.of(context) == TextDirection.rtl
              ? Icons.chevron_left_rounded
              : Icons.chevron_right_rounded,
          color: ShifaColors.textSecondary,
        ),
      ],
    ),
  );
}
