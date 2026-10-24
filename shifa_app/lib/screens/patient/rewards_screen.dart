import 'package:flutter/material.dart';

import '../../theme_tokens.dart';
import '../../widgets/navigation/patient_shell.dart';
import '../../widgets/sample_badge.dart';

class RewardsScreen extends StatelessWidget {
  const RewardsScreen({super.key});

  @override
  Widget build(BuildContext context) => PatientShell(
    title: 'المكافآت',
    selectedIndex: 5,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'المكافآت',
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'معاينة تجريبية لقسم المكافآت. لا يوجد رصيد أو برنامج نقاط فعلي.',
          style: TextStyle(color: shifaMuted, height: 1.6),
        ),
        const SizedBox(height: 16),
        const SampleBadge(),
        const SizedBox(height: 20),
        Card(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE7EFEB)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF6F0),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(Icons.redeem_outlined, color: shifaGreen),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'رصيد النقاط التجريبي',
                        style: TextStyle(
                          color: shifaInk,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        '0 نقطة · قيمة توضيحية فقط',
                        style: TextStyle(color: shifaMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8E9),
            borderRadius: BorderRadius.circular(15),
          ),
          child: const Text(
            'لا تُحتسب نقاط ولا تُستبدل مكافآت في هذه المرحلة؛ هذا القسم للعرض والتنظيم البصري فقط.',
            style: TextStyle(color: Color(0xFF78643D), height: 1.5),
          ),
        ),
      ],
    ),
  );
}
