import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/herb_check.dart';
import '../../models/medicine.dart';
import '../../services/api_client.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';

/// One medicine against herbs and foods: searches the medicine's whole official
/// label for each herb by name and shows the sentences. Never says a mix is safe.
class HerbCheckPanel extends StatefulWidget {
  const HerbCheckPanel({super.key});

  @override
  State<HerbCheckPanel> createState() => _HerbCheckPanelState();
}

class _HerbCheckPanelState extends State<HerbCheckPanel> {
  late final Future<List<HerbInfo>> _herbs = AssistantApi.herbs();
  final Set<String> _chosen = {};
  String _name = '';
  Medicine? _picked;
  HerbCheck? _result;
  bool _busy = false;
  bool _explaining = false;

  Future<HerbCheck> _ask({required bool explain}) {
    final id = _picked == null ? null : int.tryParse(_picked!.id);
    return AssistantApi.checkHerbs(
      medicineId: id,
      name: id == null ? _name.trim() : null,
      herbs: _chosen.toList(),
      explain: explain,
      language: context.isArabic ? 'ar' : 'en',
    );
  }

  Future<void> _check() async {
    if (_name.trim().isEmpty || _chosen.isEmpty) {
      showMessage(
        context,
        context.tr(
          'اختر الدواء وعشبة واحدة على الأقل.',
          'Choose the medicine and at least one herb.',
        ),
      );
      return;
    }
    setState(() {
      _busy = true;
      _result = null;
    });
    try {
      final result = await _ask(explain: false);
      if (mounted) setState(() => _result = result);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _explain() async {
    setState(() => _explaining = true);
    try {
      final result = await _ask(explain: true);
      if (mounted) setState(() => _result = result);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _explaining = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Autocomplete<Medicine>(
        displayStringForOption: (m) => m.name,
        optionsBuilder: (value) async {
          final query = value.text.trim();
          if (query.length < 2) return const <Medicine>[];
          try {
            return await ApiClient.fetchMedicines(query);
          } catch (_) {
            return const <Medicine>[];
          }
        },
        onSelected: (m) {
          _name = m.name;
          _picked = m;
        },
        fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
            TextField(
              key: const ValueKey('herb-medicine'),
              controller: controller,
              focusNode: focusNode,
              decoration: InputDecoration(
                labelText: context.tr('الدواء', 'Medicine'),
                helperText: context.tr(
                  'اختر من الكتالوج، أو اكتب الاسم العلمي بالإنجليزية.',
                  'Pick from the catalog, or type the English generic name.',
                ),
                border: const OutlineInputBorder(),
              ),
              onChanged: (text) {
                _name = text;
                if (_picked?.name != text) _picked = null;
              },
            ),
      ),
      const SizedBox(height: ShifaSpacing.md),
      Text(
        context.tr(
          'الأعشاب والأطعمة التي تتناولها (حتى 8):',
          'Herbs and foods you take (up to 8):',
        ),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: ShifaSpacing.xs),
      FutureBuilder<List<HerbInfo>>(
        future: _herbs,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Text(
              errorText(context, snapshot.error!),
              style: TextStyle(color: ShifaColors.error),
            );
          }
          final herbs = snapshot.data;
          if (herbs == null) return const LinearProgressIndicator();
          return Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final herb in herbs)
                FilterChip(
                  label: Text(context.isArabic ? herb.arabic : herb.english),
                  selected: _chosen.contains(herb.id),
                  onSelected: (on) => setState(() {
                    if (!on) {
                      _chosen.remove(herb.id);
                    } else if (_chosen.length < 8) {
                      _chosen.add(herb.id);
                    }
                  }),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: ShifaSpacing.md),
      FilledButton.icon(
        onPressed: _busy ? null : _check,
        icon: _busy
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.eco_outlined),
        label: Text(context.tr('افحص مع الأعشاب', 'Check with the herbs')),
      ),
      const SizedBox(height: ShifaSpacing.md),
      if (_result case final result?) ..._results(context, result),
    ],
  );

  List<Widget> _results(BuildContext context, HerbCheck result) {
    final named = result.results.where((r) => r.mentioned).toList();
    final silent = result.results.where((r) => !r.mentioned).toList();
    String herbName(HerbInfo h) => context.isArabic ? h.arabic : h.english;
    return [
      Text(
        context.tr(
          'بحثنا في نشرة ${result.medicineName} الرسمية (${result.searchedAs}) في: ${result.searchedSections.join('، ')}.',
          'We searched the official ${result.medicineName} label (${result.searchedAs}) in: ${result.searchedSections.join(', ')}.',
        ),
        style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12.5),
      ),
      const SizedBox(height: ShifaSpacing.sm),
      for (final r in named)
        SectionCard(
          borderColor: ShifaColors.error,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: ShifaColors.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.tr(
                        'النشرة تذكر ${herbName(r.herb)}. اسأل الصيدلي قبل الجمع.',
                        'The label mentions ${herbName(r.herb)}. Ask a pharmacist before taking both.',
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              for (final m in r.mentions)
                Padding(
                  padding: const EdgeInsets.only(top: ShifaSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        m.section,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          color: ShifaColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      SelectableText(m.text, textDirection: TextDirection.ltr),
                    ],
                  ),
                ),
            ],
          ),
        ),
      if (named.isNotEmpty) _explanation(context, result),
      if (silent.isNotEmpty)
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr(
                  'لم تذكرها النشرة: ${silent.map((r) => herbName(r.herb)).join('، ')}.',
                  'Not named in the label: ${silent.map((r) => herbName(r.herb)).join(', ')}.',
                ),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                context.tr(
                  'هذا لا يعني أن الجمع آمن: النشرة الأمريكية لا تذكر كل الأعشاب. اسأل الصيدلي.',
                  'That does not mean the mix is safe: US labels do not list every herb. Ask a pharmacist.',
                ),
                style: TextStyle(color: ShifaColors.textSecondary),
              ),
            ],
          ),
        ),
      if (result.general.isNotEmpty)
        SectionCard(
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            shape: const Border(),
            leading: const Icon(Icons.eco_outlined),
            title: Text(
              context.tr(
                'ما تقوله النشرة عن المنتجات العشبية عمومًا',
                'What the label says about herbal products in general',
              ),
            ),
            childrenPadding: const EdgeInsets.all(ShifaSpacing.md),
            children: [
              for (final m in result.general)
                Padding(
                  padding: const EdgeInsets.only(bottom: ShifaSpacing.xs),
                  child: SelectableText(m.text, textDirection: TextDirection.ltr),
                ),
            ],
          ),
        ),
    ];
  }

  Widget _explanation(BuildContext context, HerbCheck result) {
    final text = result.explanation;
    return SectionCard(
      color: ShifaColors.primaryContainer.withValues(alpha: 0.35),
      borderColor: ShifaColors.primary.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (text == null) ...[
            Text(
              result.explanationNote ??
                  context.tr(
                    'النص بالإنجليزية الطبية؟ يشرحه لك المساعد الذكي بكلمات بسيطة، من جمل النشرة فقط.',
                    'Hard medical English? The AI assistant can put it in simple words, from the label sentences only.',
                  ),
              style: TextStyle(color: ShifaColors.textSecondary, height: 1.6),
            ),
            if (result.explanationNote == null) ...[
              const SizedBox(height: ShifaSpacing.sm),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: _explaining ? null : _explain,
                  icon: _explaining
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome_rounded),
                  label: Text(
                    context.tr('اشرحها لي ببساطة', 'Explain it simply'),
                  ),
                ),
              ),
            ],
          ] else ...[
            Row(
              children: [
                Icon(Icons.auto_awesome_outlined, color: ShifaColors.primary, size: 20),
                const SizedBox(width: 8),
                Text(
                  context.tr('شرح المساعد الذكي', 'The AI assistant explains'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: ShifaSpacing.sm),
            SelectableText(text, style: const TextStyle(height: 1.7)),
          ],
        ],
      ),
    );
  }
}
