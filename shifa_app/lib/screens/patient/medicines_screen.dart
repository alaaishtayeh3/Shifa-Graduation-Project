import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../theme_tokens.dart';
import '../../models/medicine.dart';
import '../../services/api_client.dart';
import '../../widgets/async_states.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

class MedicinesScreen extends StatefulWidget {
  const MedicinesScreen({super.key, this.query = ''});
  final String query;

  @override
  State<MedicinesScreen> createState() => _MedicinesScreenState();
}

class _MedicinesScreenState extends State<MedicinesScreen> {
  late final TextEditingController _controller;
  late Future<List<Medicine>> _medicines;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.query);
    _medicines = ApiClient.fetchMedicines(widget.query.trim());
  }

  void _search(String value) {
    setState(() {
      _medicines = ApiClient.fetchMedicines(value.trim());
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PatientShell(
      title: context.tr('الأدوية', 'Medicines'),
      selectedIndex: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('الأدوية', 'Medicines'),
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 7),
          Text(
            context.tr(
              'ابحث عن دواء، ثم افتح مقارنة العروض بين الصيدليات.',
              'Search for a medicine, then open the comparison of offers between pharmacies.',
            ),
            style: const TextStyle(color: shifaMuted),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _controller,
            textInputAction: TextInputAction.search,
            onSubmitted: _search,
            decoration: InputDecoration(
              hintText: context.tr(
                'اسم الدواء أو المادة الفعالة',
                'Medicine or active ingredient',
              ),
              prefixIcon: const Icon(Icons.search, color: shifaGreen),
              suffixIcon: IconButton(
                tooltip: context.tr('بحث', 'Search'),
                onPressed: () => _search(_controller.text),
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
          FutureBuilder<List<Medicine>>(
            future: _medicines,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LoadingBlock();
              }
              if (snapshot.hasError) {
                return ErrorBlock(
                  message: snapshot.error.toString(),
                  onRetry: () => _search(_controller.text),
                );
              }
              final matches = snapshot.data!;
              if (matches.isEmpty) {
                final hasQuery = _controller.text.trim().isNotEmpty;
                return EmptyState(
                  icon: Icons.medication_outlined,
                  title: context.tr(
                    hasQuery
                        ? 'لا توجد أدوية مطابقة لبحثك.'
                        : 'لا توجد أدوية للعرض حاليًا.',
                    hasQuery
                        ? 'No medicines match your search.'
                        : 'There are no medicines to show right now.',
                  ),
                  message: hasQuery
                      ? context.tr(
                          'جرّب اسمًا آخر أو امسح البحث لعرض جميع الأدوية.',
                          'Try another name or clear the search to browse all medicines.',
                        )
                      : null,
                  actionLabel: hasQuery
                      ? context.tr('مسح البحث', 'Clear search')
                      : null,
                  onAction: hasQuery
                      ? () {
                          _controller.clear();
                          _search('');
                        }
                      : null,
                );
              }
              return Column(
                children: [
                  for (final medicine in matches)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _MedicineCard(medicine: medicine),
                    ),
                ],
              );
            },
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
                      _Tag(
                        label: context.tr('يتطلب وصفة', 'Needs a prescription'),
                        warning: true,
                      ),
                    _Tag(
                      label: context.tr(
                        '${medicine.offerCount} عروض',
                        '${medicine.offerCount} offers',
                      ),
                    ),
                  ],
                ),
              ],
            );
            final action = FilledButton.tonalIcon(
              onPressed: () => Navigator.of(
                context,
              ).pushNamed(AppRoutes.patientMedicineDetail, arguments: medicine),
              icon: const Icon(Icons.compare_arrows_rounded),
              label: Text(context.tr('تفاصيل الدواء', 'View details')),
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
