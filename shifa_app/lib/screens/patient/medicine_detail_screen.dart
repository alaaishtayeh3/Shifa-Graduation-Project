import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/medicine.dart';
import '../../services/api_client.dart';
import '../../services/cart_store.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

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
        PageHeading(
          title: medicine.name,
          subtitle: context.tr(
            'المعلومات المتاحة في كتالوج شفاء.',
            'Information available in the Shifa catalog.',
          ),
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
                    ? const Color(0xFF9B5727)
                    : shifaDeepGreen,
              ),
              const SizedBox(height: 12),
              Text(
                context.tr(
                  'تحقّق من تعليمات العبوة واستشر الصيدلي. الأدوية التي تتطلب وصفة تحتاج مراجعة الصيدلي قبل صرفها.',
                  'Check the package instructions and ask a pharmacist. Prescription medicines need pharmacist review before dispensing.',
                ),
                style: const TextStyle(color: shifaMuted, height: 1.5),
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
        AsyncSection<List<PharmacyOffer>>(
          load: () => ApiClient.fetchOffers(medicine.id),
          builder: (context, offers, reload) {
            if (offers.isEmpty) {
              return SectionCard(
                child: Text(
                  context.tr(
                    'لا توجد عروض لهذا الدواء حاليًا.',
                    'No offers for this medicine right now.',
                  ),
                ),
              );
            }
            return Column(
              children: [
                for (final offer in offers)
                  SectionCard(
                    child: Row(
                      children: [
                        const Icon(
                          Icons.local_pharmacy_outlined,
                          color: shifaGreen,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                offer.pharmacyName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: shifaInk,
                                ),
                              ),
                              Text(
                                offer.area,
                                style: const TextStyle(color: shifaMuted),
                              ),
                              Text(
                                offer.available
                                    ? context.tr('متوفر', 'Available')
                                    : context.tr('غير متوفر', 'Unavailable'),
                                style: TextStyle(
                                  color: offer.available
                                      ? shifaDeepGreen
                                      : const Color(0xFF9B5727),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${offer.price.toStringAsFixed(2)} ₪',
                              style: const TextStyle(
                                color: shifaDeepGreen,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            IconButton(
                              tooltip: context.tr(
                                'أضف إلى السلة',
                                'Add to cart',
                              ),
                              onPressed: !offer.available
                                  ? null
                                  : () {
                                      CartStore.instance.addOrIncrement(
                                        medicine: medicine,
                                        offer: offer,
                                      );
                                      showMessage(
                                        context,
                                        context.tr(
                                          'تمت إضافة الدواء إلى السلة.',
                                          'Medicine added to cart.',
                                        ),
                                      );
                                    },
                              icon: const Icon(Icons.add_shopping_cart_rounded),
                            ),
                          ],
                        ),
                      ],
                    ),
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
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 150,
          child: Text(label, style: const TextStyle(color: shifaMuted)),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: shifaInk,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}
