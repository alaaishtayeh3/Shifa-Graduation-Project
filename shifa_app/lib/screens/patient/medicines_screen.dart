import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../data/sample_catalog.dart';
import '../../theme_tokens.dart';
import '../../models/medicine.dart';
import '../../widgets/navigation/patient_shell.dart';
import '../../widgets/sample_badge.dart';

class MedicinesScreen extends StatefulWidget {
  const MedicinesScreen({super.key, this.query = ''});
  final String query;

  @override
  State<MedicinesScreen> createState() => _MedicinesScreenState();
}

class _MedicinesScreenState extends State<MedicinesScreen> {
  late final TextEditingController _controller;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _query = widget.query;
    _controller = TextEditingController(text: widget.query);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final matches = sampleMedicines.where((medicine) {
      final term = _query.trim().toLowerCase();
      return term.isEmpty ||
          medicine.name.toLowerCase().contains(term) ||
          medicine.genericName.toLowerCase().contains(term);
    }).toList();
    return PatientShell(
      title: 'الأدوية',
      selectedIndex: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'الأدوية',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 7),
          const Text(
            'ابحث في قائمة أمثلة تجريبية، ثم افتح مقارنة العروض.',
            style: TextStyle(color: shifaMuted),
          ),
          const SizedBox(height: 16),
          const SampleBadge(),
          const SizedBox(height: 18),
          TextField(
            controller: _controller,
            textInputAction: TextInputAction.search,
            onSubmitted: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: 'اسم الدواء أو المادة الفعالة',
              prefixIcon: const Icon(Icons.search, color: shifaGreen),
              suffixIcon: IconButton(
                tooltip: 'بحث',
                onPressed: () => setState(() => _query = _controller.text),
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(color: Color(0xFFE7EFEB)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(color: Color(0xFFE7EFEB)),
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (matches.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'لا توجد نتائج ضمن الأمثلة التجريبية.',
                textAlign: TextAlign.center,
                style: TextStyle(color: shifaMuted),
              ),
            )
          else
            ...matches.map(
              (medicine) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _MedicineCard(medicine: medicine),
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            'المعلومات والأسعار والتوفر هنا خيالية للعرض فقط ولا تمثل مخزونًا حقيقيًا.',
            style: TextStyle(color: shifaMuted, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _MedicineCard extends StatelessWidget {
  const _MedicineCard({required this.medicine});
  final Medicine medicine;

  @override
  Widget build(BuildContext context) {
    final offers = sampleOffers[medicine.id] ?? const <PharmacyOffer>[];
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE9F0EC)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 520;
            final details = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  medicine.name,
                  style: const TextStyle(
                    color: shifaInk,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${medicine.genericName} · ${medicine.strength}',
                  style: const TextStyle(color: shifaMuted, height: 1.5),
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 8,
                  runSpacing: 7,
                  children: [
                    _Tag(label: medicine.category),
                    if (medicine.requiresPrescription)
                      const _Tag(label: 'يتطلب وصفة', warning: true),
                    _Tag(label: '${offers.length} عروض تجريبية'),
                  ],
                ),
              ],
            );
            final action = FilledButton.tonalIcon(
              onPressed: () => Navigator.of(context).pushNamed(
                AppRoutes.patientMedicineComparison,
                arguments: medicine,
              ),
              icon: const Icon(Icons.compare_arrows_rounded),
              label: const Text('قارن العروض'),
            );
            return compact
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [details, const SizedBox(height: 14), action],
                  )
                : Row(
                    children: [
                      Expanded(child: details),
                      const SizedBox(width: 16),
                      action,
                    ],
                  );
          },
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, this.warning = false});
  final String label;
  final bool warning;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: warning ? const Color(0xFFFFF1E8) : const Color(0xFFEAF6F0),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 11,
        color: warning ? const Color(0xFF9B5727) : shifaDeepGreen,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
