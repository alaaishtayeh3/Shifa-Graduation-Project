import 'package:flutter/material.dart';

import '../../data/sample_catalog.dart';
import '../../theme_tokens.dart';
import '../../models/medicine.dart';
import '../../widgets/navigation/patient_shell.dart';
import '../../widgets/sample_badge.dart';

class MedicineComparisonScreen extends StatelessWidget {
  const MedicineComparisonScreen({super.key, required this.medicine});
  final Medicine medicine;

  @override
  Widget build(BuildContext context) {
    final offers = sampleOffers[medicine.id] ?? const <PharmacyOffer>[];
    return PatientShell(
      title: 'مقارنة الأسعار',
      selectedIndex: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'مقارنة العروض',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            '${medicine.name} · ${medicine.strength}',
            style: const TextStyle(color: shifaMuted),
          ),
          const SizedBox(height: 16),
          const SampleBadge(),
          const SizedBox(height: 18),
          if (offers.isEmpty)
            const Text('لا توجد عروض تجريبية لهذا الدواء.')
          else
            ...offers.map(
              (offer) => Card(
                color: Colors.white,
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(17),
                  side: const BorderSide(color: Color(0xFFE9F0EC)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(17),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth < 500;
                      final pharmacy = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            offer.pharmacyName,
                            style: const TextStyle(
                              color: shifaInk,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'المنطقة: ${offer.area}',
                            style: const TextStyle(color: shifaMuted),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                offer.available
                                    ? Icons.check_circle_outline
                                    : Icons.remove_circle_outline,
                                size: 17,
                                color: offer.available
                                    ? shifaGreen
                                    : const Color(0xFFB77936),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                offer.available
                                    ? 'متوفر (مثال)'
                                    : 'غير متوفر (مثال)',
                                style: TextStyle(
                                  color: offer.available
                                      ? shifaDeepGreen
                                      : const Color(0xFF9B672E),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                      final price = Text(
                        '${offer.price.toStringAsFixed(2)} ₪',
                        style: const TextStyle(
                          color: shifaDeepGreen,
                          fontWeight: FontWeight.w800,
                          fontSize: 21,
                        ),
                      );
                      return compact
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                pharmacy,
                                const SizedBox(height: 12),
                                price,
                              ],
                            )
                          : Row(
                              children: [
                                Expanded(child: pharmacy),
                                price,
                              ],
                            );
                    },
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            'هذه المقارنة تستخدم أسعارًا وحالات توفر خيالية للعرض فقط. تحقّق من الصيدلية مباشرة قبل اتخاذ قرار صحي.',
            style: TextStyle(color: shifaMuted, height: 1.6, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
