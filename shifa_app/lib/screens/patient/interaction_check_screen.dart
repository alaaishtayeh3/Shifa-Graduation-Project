import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/assistant_answer.dart';
import '../../models/medicine.dart';
import '../../services/api_client.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';
import '../../widgets/not_connected_notice.dart';
import '../../widgets/admin/admin_ui.dart' show FilterChips;
import 'herb_check_panel.dart';

/// What one medicine's official label says about interactions.
class _Label {
  _Label(this.typed, {this.answer, this.error});

  final String typed;
  final AssistantAnswer? answer;
  final Object? error;

  String get text => answer?.sections.map((s) => s.text).join('\n') ?? '';

  /// The server shortens long sections, so the rest was never searched.
  bool get cut => answer?.sections.any((s) => s.truncated) ?? false;

  /// The English generic name the label was found under.
  String get generic {
    final searched = answer?.searchedAs ?? '';
    return (searched.isEmpty ? typed : searched).toLowerCase();
  }
}

/// The sentences of [text] that name [medicine] as a whole word.
List<String> sentencesNaming(String text, String medicine) {
  if (medicine.trim().length < 3) return const [];
  final word = RegExp(
    '\\b${RegExp.escape(medicine.trim())}\\b',
    caseSensitive: false,
  );
  return text
      .split(RegExp(r'(?<=[.!?])\s+|\n'))
      .where(word.hasMatch)
      .map((s) => s.trim())
      .take(3)
      .toList();
}

/// Shows the interaction sections of several medicines side by side and points
/// out where one label names another. It can never tell that a mix is safe.
class InteractionCheckScreen extends StatefulWidget {
  const InteractionCheckScreen({super.key});

  @override
  State<InteractionCheckScreen> createState() => _InteractionCheckScreenState();
}

class _InteractionCheckScreenState extends State<InteractionCheckScreen> {
  final List<String> _names = ['', ''];
  final List<Medicine?> _picked = [null, null];
  List<_Label>? _labels;
  bool _busy = false;

  /// False: medicines against each other. True: one medicine against herbs.
  bool _herbs = false;

  Future<_Label> _load(String name, Medicine? medicine) async {
    try {
      final id = medicine == null ? null : int.tryParse(medicine.id);
      final answer = id != null
          ? await AssistantApi.medicineInfo(id, topic: 'interactions')
          : await AssistantApi.search(name, topic: 'interactions');
      return _Label(name, answer: answer);
    } catch (error) {
      return _Label(name, error: error);
    }
  }

  Future<void> _check() async {
    final chosen = [
      for (var i = 0; i < _names.length; i++)
        if (_names[i].trim().isNotEmpty) (_names[i].trim(), _picked[i]),
    ];
    if (chosen.length < 2) {
      showMessage(
        context,
        context.tr('أدخل دواءين على الأقل.', 'Enter at least two medicines.'),
      );
      return;
    }
    setState(() => _busy = true);
    final labels = await Future.wait([
      for (final (name, medicine) in chosen) _load(name, medicine),
    ]);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _labels = labels;
    });
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('فحص التعارض', 'Interaction check'),
    selectedIndex: 10,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr(
            'فحص التعارض بين الأدوية',
            'Check medicines for interactions',
          ),
          subtitle: context.tr(
            'نعرض ما تقوله النشرة الرسمية (FDA) لكل دواء عن التداخلات مع الأدوية الأخرى والأعشاب.',
            'We show what each official FDA label says about interactions with other medicines and herbs.',
          ),
        ),
        SectionCard(
          color: ShifaColors.warningContainer,
          borderColor: ShifaColors.warningContainer,
          child: Text(
            context.tr(
              'هذا ليس حكمًا طبيًا ولا يستطيع تأكيد أن الجمع آمن. قد تذكر النشرة مجموعة الدواء لا اسمه. اسأل الصيدلي دائمًا.',
              'This is not medical advice and cannot confirm a mix is safe. A label may name a drug group rather than the medicine. Always ask a pharmacist.',
            ),
          ),
        ),
        AuthGate(
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilterChips<bool>(
                options: {
                  false: context.tr('دواء مع دواء', 'Medicine with medicine'),
                  true: context.tr('دواء مع أعشاب', 'Medicine with herbs'),
                },
                selected: _herbs,
                onSelected: (value) => setState(() => _herbs = value),
              ),
              const SizedBox(height: ShifaSpacing.md),
              if (_herbs) const HerbCheckPanel() else ..._medicinesForm(context),
            ],
          ),
        ),
      ],
    ),
  );

  List<Widget> _medicinesForm(BuildContext context) => [
              for (var i = 0; i < _names.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: ShifaSpacing.sm),
                  child: _field(context, i),
                ),
              if (_names.length < 4)
                TextButton.icon(
                  onPressed: () => setState(() {
                    _names.add('');
                    _picked.add(null);
                  }),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(context.tr('دواء آخر', 'Another medicine')),
                ),
              FilledButton.icon(
                onPressed: _busy ? null : _check,
                icon: _busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.fact_check_outlined),
                label: Text(context.tr('افحص', 'Check')),
              ),
              const SizedBox(height: ShifaSpacing.md),
              if (_labels != null) ..._results(context, _labels!),
  ];

  Widget _field(BuildContext context, int index) => Autocomplete<Medicine>(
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
      _names[index] = m.name;
      _picked[index] = m;
    },
    fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
        TextField(
          controller: controller,
          focusNode: focusNode,
          decoration: InputDecoration(
            labelText: context.tr(
              'الدواء ${index + 1}',
              'Medicine ${index + 1}',
            ),
            helperText: context.tr(
              'اختر من الكتالوج، أو اكتب الاسم العلمي بالإنجليزية.',
              'Pick from the catalog, or type the English generic name.',
            ),
            border: const OutlineInputBorder(),
          ),
          onChanged: (text) {
            _names[index] = text;
            if (_picked[index]?.name != text) _picked[index] = null;
          },
        ),
  );

  List<Widget> _results(BuildContext context, List<_Label> labels) {
    final mentions = [
      for (final from in labels)
        for (final other in labels)
          if (!identical(from, other))
            if (sentencesNaming(from.text, other.generic)
                case final sentences when sentences.isNotEmpty)
              (from, other, sentences),
    ];
    final cut = [for (final label in labels) if (label.cut) label.typed];
    return [
      if (cut.isNotEmpty)
        NotConnectedNotice.warning(
          context.tr(
            'قسم التداخلات طويل ووصلنا مختصرًا لـ: ${cut.join('، ')}. الجزء المقصوص لم يُفحص، فاقرأ النشرة كاملة أو اسأل الصيدلي.',
            'The interactions section was shortened for: ${cut.join(', ')}. The cut part was not searched, so read the full leaflet or ask a pharmacist.',
          ),
        ),
      if (mentions.isEmpty)
        SectionCard(
          child: Text(
            context.tr(
              'لم نجد اسم أي دواء مذكورًا في نشرة الآخر. هذا لا يعني أن الجمع آمن: اقرأ النصوص أدناه واسأل الصيدلي.',
              'No label names one of the other medicines. That does not mean the mix is safe: read the texts below and ask a pharmacist.',
            ),
          ),
        ),
      for (final (from, other, sentences) in mentions)
        SectionCard(
          borderColor: ShifaColors.error,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(
                  'نشرة ${from.typed} تذكر ${other.typed}. اسأل الصيدلي قبل الجمع بينهما.',
                  'The ${from.typed} label mentions ${other.typed}. Ask a pharmacist before taking both.',
                ),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              for (final sentence in sentences)
                Padding(
                  padding: const EdgeInsets.only(top: ShifaSpacing.xs),
                  child: Text(sentence, textDirection: TextDirection.ltr),
                ),
            ],
          ),
        ),
      for (final label in labels)
        SectionCard(
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            shape: const Border(),
            title: Text(label.typed),
            subtitle: Text(
              label.error != null
                  ? context.tr(
                      'تعذّر جلب النشرة. لم يُفحص هذا الدواء.',
                      'Could not get the label. This medicine was not checked.',
                    )
                  : label.text.isEmpty
                  ? context.tr(
                      'لا يوجد قسم تداخلات في النشرة. لم يُفحص.',
                      'The label has no interactions section. Not checked.',
                    )
                  : context.tr('نص قسم التداخلات', 'Interactions section'),
            ),
            childrenPadding: const EdgeInsets.all(ShifaSpacing.md),
            children: [
              if (label.text.isNotEmpty)
                Text(label.text, textDirection: TextDirection.ltr),
            ],
          ),
        ),
    ];
  }
}
