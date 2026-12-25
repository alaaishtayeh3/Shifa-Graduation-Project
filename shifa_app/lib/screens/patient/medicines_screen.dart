import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../theme_tokens.dart';
import '../../models/medicine.dart';
import '../../services/favorites_store.dart';
import '../../services/api_client.dart';
import '../../widgets/async_states.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';
import '../../widgets/visuals.dart';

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

  void _clearSearch() {
    _controller.clear();
    _search('');
  }

  String _errorMessage(BuildContext context, Object? error) {
    if (error is ApiException) {
      final statusCode =
          error.statusCode ??
          int.tryParse(
            RegExp(r'خطأ من الخادم \((\d+)\)')
                    .firstMatch(error.message)
                    ?.group(1) ??
                '',
          );
      if (statusCode != null) {
        return context.tr(
          'خطأ من الخادم ($statusCode).',
          'Server error ($statusCode).',
        );
      }
      if (error.message == 'انتهت مهلة الاتصال بالخادم.') {
        return context.tr(
          'انتهت مهلة الاتصال بالخادم.',
          'The request timed out. Please try again.',
        );
      }
      if (error.message.startsWith('تعذّر الاتصال بالخادم')) {
        return context.tr(
          'تعذّر الاتصال بالخادم. تأكد من تشغيله ثم حاول مرة أخرى.',
          'Could not connect to the server. Check the connection and retry.',
        );
      }
      // Preserve unfamiliar details for Arabic users; avoid displaying an
      // untranslated API message to English users.
      return context.tr(
        error.message,
        'Could not load medicines. Please retry.',
      );
    }
    final details = error?.toString() ?? '';
    return context.tr(
      'تعذر تحميل الأدوية: $details',
      'Could not load medicines: $details',
    );
  }

  void _onSearchTextChanged(String _) => setState(() {});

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
          PageHeading(
            title: context.tr('الأدوية', 'Medicines'),
            subtitle: context.tr(
              'ابحث عن دواء، وافتح تفاصيله لمقارنة العروض بين الصيدليات.',
              'Search for a medicine, open its details, and compare pharmacy offers.',
            ),
          ),
          SectionCard(
            padding: const EdgeInsets.all(ShifaSpacing.sm),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onSubmitted: _search,
              onChanged: _onSearchTextChanged,
              decoration: InputDecoration(
                hintText: context.tr(
                  'اسم الدواء أو المادة الفعالة',
                  'Medicine or active ingredient',
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: ShifaColors.primary,
                ),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: context.tr('بحث', 'Search'),
                      style: IconButton.styleFrom(
                        minimumSize: const Size.square(ShifaSizes.touchTarget),
                      ),
                      onPressed: () => _search(_controller.text),
                      icon: const Icon(Icons.search_rounded),
                    ),
                    if (_controller.text.isNotEmpty)
                      IconButton(
                        tooltip: context.tr('مسح البحث', 'Clear search'),
                        style: IconButton.styleFrom(
                          minimumSize: const Size.square(
                            ShifaSizes.touchTarget,
                          ),
                        ),
                        onPressed: _clearSearch,
                        icon: const Icon(Icons.close_rounded),
                      ),
                  ],
                ),
                filled: true,
                fillColor: ShifaColors.surface,
                contentPadding: const EdgeInsetsDirectional.fromSTEB(
                  ShifaSpacing.md,
                  ShifaSpacing.md,
                  ShifaSpacing.md,
                  ShifaSpacing.md,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(ShifaRadii.control),
                  borderSide: BorderSide(color: ShifaColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(ShifaRadii.control),
                  borderSide: BorderSide(color: ShifaColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(ShifaRadii.control),
                  borderSide: const BorderSide(
                    color: ShifaColors.primary,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: ShifaSpacing.sm),
          Text(
            context.tr(
              'نطاق البحث: اسم الدواء والمادة الفعالة.',
              'Search matches medicine names and active ingredients.',
            ),
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: ShifaColors.textSecondary),
          ),
          const SizedBox(height: ShifaSpacing.md),
          FutureBuilder<List<Medicine>>(
            future: _medicines,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LoadingBlock();
              }
              if (snapshot.hasError) {
                return ErrorBlock(
                  message: _errorMessage(context, snapshot.error),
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
              return CardGrid(
                children: [
                  for (final medicine in matches)
                    Padding(
                      padding: const EdgeInsets.only(bottom: ShifaSpacing.sm),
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
    return SectionCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(ShifaSpacing.md),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < ShifaBreakpoints.compact;
          final details = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      medicine.name,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: ShifaColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  ListenableBuilder(
                    listenable: FavoritesStore.instance,
                    builder: (context, _) => IconButton(
                      tooltip: context.tr('المفضلة', 'Favorite'),
                      onPressed: () =>
                          FavoritesStore.instance.toggleMedicine(medicine),
                      icon: Icon(
                        FavoritesStore.instance.hasMedicine(medicine.id)
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: ShifaColors.error,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ShifaSpacing.xxs),
              Text(
                medicine.genericName,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: ShifaColors.textSecondary),
              ),
              const SizedBox(height: ShifaSpacing.xxs),
              Text(
                '${context.tr('التركيز', 'Strength')}: ${medicine.strength}',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: ShifaColors.textSecondary),
              ),
              const SizedBox(height: ShifaSpacing.sm),
              Wrap(
                spacing: ShifaSpacing.xs,
                runSpacing: ShifaSpacing.xs,
                children: [
                  StatusChip(label: medicine.category, color: ShifaColors.info),
                  StatusChip(
                    label: medicine.requiresPrescription
                        ? context.tr('يتطلب وصفة', 'Prescription required')
                        : context.tr(
                            'لا يتطلب وصفة',
                            'No prescription required',
                          ),
                    color: medicine.requiresPrescription
                        ? ShifaColors.warning
                        : ShifaColors.success,
                  ),
                  StatusChip(
                    label: context.tr(
                      '${medicine.offerCount} عروض',
                      '${medicine.offerCount} offers',
                    ),
                    color: ShifaColors.info,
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
          final body = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CategoryThumb(category: medicine.category, size: 52),
              const SizedBox(width: ShifaSpacing.sm),
              Expanded(child: details),
            ],
          );
          return compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    body,
                    const SizedBox(height: ShifaSpacing.md),
                    action,
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: body),
                    const SizedBox(width: ShifaSpacing.md),
                    action,
                  ],
                );
        },
      ),
    );
  }
}
