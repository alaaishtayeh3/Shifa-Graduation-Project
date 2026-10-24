import 'package:flutter/material.dart';

import '../../data/sample_catalog.dart';
import '../../theme_tokens.dart';
import '../../widgets/navigation/patient_shell.dart';
import '../../widgets/sample_badge.dart';

class PharmacyDirectoryScreen extends StatelessWidget {
  const PharmacyDirectoryScreen({super.key});

  @override
  Widget build(BuildContext context) => PatientShell(
    title: 'دليل الصيدليات',
    selectedIndex: 2,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'دليل الصيدليات',
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'معلومات تعريفية ضمن واجهة تجريبية.',
          style: TextStyle(color: shifaMuted),
        ),
        const SizedBox(height: 16),
        const SampleBadge(),
        const SizedBox(height: 18),
        ...samplePharmacies.map(
          (pharmacy) => Card(
            color: Colors.white,
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: Color(0xFFE9F0EC)),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 10,
              ),
              leading: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF6F0),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.local_pharmacy_outlined,
                  color: shifaGreen,
                ),
              ),
              title: Text(
                pharmacy.pharmacyName,
                style: const TextStyle(
                  color: shifaInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  'المنطقة: ${pharmacy.area} · موقع تجريبي',
                  style: const TextStyle(color: shifaMuted),
                ),
              ),
              trailing: const Icon(
                Icons.location_on_outlined,
                color: shifaGreen,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'الأسماء والمناطق هنا خيالية. لا يوجد تحديد موقع أو بيانات اتصال حقيقية.',
          style: TextStyle(color: shifaMuted, fontSize: 12, height: 1.6),
        ),
      ],
    ),
  );
}
