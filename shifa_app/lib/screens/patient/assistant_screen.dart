import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/assistant_answer.dart';
import '../../models/medicine.dart';
import '../../services/api_client.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// Asks questions about a medicine. Answers are quotes from the official FDA drug label.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key, this.initialMedicine});

  final Medicine? initialMedicine;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

/// One question and the answer to it.
class _Exchange {
  _Exchange(this.heading, this.answer);

  final String heading;
  final AssistantAnswer answer;
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _medicineField = TextEditingController();
  final _question = TextEditingController();
  Medicine? _medicine;
  bool _busy = false;
  final List<_Exchange> _exchanges = [];
  late final Future<List<TopicInfo>> _topics = AssistantApi.topics();

  @override
  void initState() {
    super.initState();
    _medicine = widget.initialMedicine;
    _medicineField.text = widget.initialMedicine?.name ?? '';
  }

  @override
  void dispose() {
    _medicineField.dispose();
    _question.dispose();
    super.dispose();
  }

  /// The medicine to ask about: the one picked from the catalog, or whatever was typed.
  bool get _hasMedicine =>
      _medicine != null || _medicineField.text.trim().isNotEmpty;

  Future<void> _run(
    String heading,
    Future<AssistantAnswer> Function() request,
  ) async {
    if (_busy) return;
    if (!_hasMedicine) {
      showMessage(
        context,
        context.tr('اختر الدواء أولًا.', 'Choose the medicine first.'),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final answer = await request();
      if (mounted) {
        setState(() => _exchanges.insert(0, _Exchange(heading, answer)));
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _ask() async {
    final text = _question.text.trim();
    if (text.length < 3) {
      showMessage(
        context,
        context.tr(
          'اكتب سؤالك (3 أحرف على الأقل).',
          'Type your question (at least 3 characters).',
        ),
      );
      return;
    }
    await _run(
      text,
      () => AssistantApi.ask(
        medicineId: _medicine == null ? null : int.tryParse(_medicine!.id),
        name: _medicineField.text.trim(),
        question: text,
      ),
    );
    if (mounted) _question.clear();
  }

  Future<void> _topic(TopicInfo topic) => _run(
    topic.title.pick(context.isArabic),
    () => _medicine != null
        ? AssistantApi.medicineInfo(int.parse(_medicine!.id), topic: topic.key)
        : AssistantApi.search(_medicineField.text.trim(), topic: topic.key),
  );

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('مساعد الأدوية', 'Medicine assistant'),
    selectedIndex: 10,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('مساعد الأدوية', 'Medicine assistant'),
          subtitle: context.tr(
            'اسأل عن دواء وسننقل لك الجواب من النشرة الرسمية للدواء لدى إدارة الغذاء والدواء الأمريكية (FDA).',
            'Ask about a medicine and we quote the answer from its official U.S. FDA drug label.',
          ),
        ),
        const _SafetyBanner(),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: OutlinedButton.icon(
            onPressed: () =>
                Navigator.of(context)
                    .pushNamed(AppRoutes.patientInteractionCheck),
            icon: const Icon(Icons.fact_check_outlined),
            label: Text(
              context.tr(
                'فحص التعارض بين دواءين أو أكثر',
                'Check two or more medicines for interactions',
              ),
            ),
          ),
        ),
        AuthGate(
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Autocomplete<Medicine>(
                      initialValue: TextEditingValue(text: _medicineField.text),
                      displayStringForOption: (m) =>
                          '${m.name} (${m.genericName})',
                      optionsBuilder: (value) async {
                        final query = value.text.trim();
                        if (query.length < 2) return const <Medicine>[];
                        try {
                          return await ApiClient.fetchMedicines(query);
                        } catch (_) {
                          return const <Medicine>[];
                        }
                      },
                      onSelected: (m) => setState(() {
                        _medicine = m;
                        _medicineField.text = m.name;
                      }),
                      fieldViewBuilder:
                          (
                            context,
                            controller,
                            focusNode,
                            onSubmitted,
                          ) => TextField(
                            controller: controller,
                            focusNode: focusNode,
                            decoration: InputDecoration(
                              labelText: context.tr('الدواء', 'Medicine'),
                              helperText: context.tr(
                                'اختر من الكتالوج، أو اكتب الاسم العلمي بالإنجليزية.',
                                'Pick from the catalog, or type the English generic name.',
                              ),
                              prefixIcon: const Icon(Icons.medication_outlined),
                              border: const OutlineInputBorder(),
                            ),
                            onChanged: (text) => setState(() {
                              _medicineField.text = text;
                              if (_medicine != null && _medicine!.name != text) {
                                _medicine = null;
                              }
                            }),
                          ),
                    ),
                    const SizedBox(height: 14),
                    FutureBuilder<List<TopicInfo>>(
                      future: _topics,
                      builder: (context, snapshot) {
                        final topics = snapshot.data ?? const <TopicInfo>[];
                        if (topics.isEmpty) return const SizedBox.shrink();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('اختر موضوعًا:', 'Pick a topic:'),
                              style: TextStyle(
                                color: shifaMuted,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final topic in topics)
                                  ActionChip(
                                    label: Text(
                                      topic.title.pick(context.isArabic),
                                    ),
                                    onPressed: _busy || !_hasMedicine
                                        ? null
                                        : () => _topic(topic),
                                  ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _question,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _ask(),
                      decoration: InputDecoration(
                        labelText: context.tr(
                          'أو اكتب سؤالك',
                          'Or type your question',
                        ),
                        hintText: context.tr(
                          'مثال: ما هي الآثار الجانبية؟',
                          'e.g. What are the side effects?',
                        ),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: context.tr('اسأل', 'Ask'),
                          onPressed: _busy ? null : _ask,
                          icon: _busy
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.send_rounded),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_exchanges.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Text(
                    context.tr(
                      'ستظهر الإجابات هنا. المساعد لا يشخّص ولا يصف علاجًا.',
                      'Answers appear here. The assistant does not diagnose or prescribe.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: shifaMuted, height: 1.5),
                  ),
                ),
              for (final exchange in _exchanges)
                _AnswerCard(exchange: exchange),
            ],
          ),
        ),
      ],
    ),
  );
}

class _SafetyBanner extends StatelessWidget {
  const _SafetyBanner();

  @override
  Widget build(BuildContext context) => SectionCard(
    color: ShifaColors.warningContainer,
    borderColor: ShifaColors.border,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.health_and_safety_outlined, color: ShifaColors.warning),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            context.tr(
              'للتثقيف فقط وليس نصيحة طبية. النشرات أمريكية وقد تختلف عن الدواء المباع في فلسطين. استشر طبيبك أو الصيدلي قبل تناول أي دواء أو تغيير الجرعة.',
              'For education only, not medical advice. The labels are American and may differ from medicines sold in Palestine. Ask your doctor or pharmacist before taking a medicine or changing a dose.',
            ),
            style: TextStyle(
              color: ShifaColors.warning,
              height: 1.5,
              fontSize: 13,
            ),
          ),
        ),
      ],
    ),
  );
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.exchange});

  final _Exchange exchange;

  @override
  Widget build(BuildContext context) {
    final answer = exchange.answer;
    final arabic = context.isArabic;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.chat_bubble_outline_rounded,
                size: 18,
                color: shifaGreen,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${answer.medicineName} — ${exchange.heading}',
                  style: TextStyle(
                    color: shifaInk,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (answer.caution != null) ...[
            const SizedBox(height: 10),
            _Notice(
              text: answer.caution!.pick(arabic),
              color: ShifaColors.warning,
              icon: Icons.warning_amber_rounded,
            ),
          ],
          if (answer.message != null) ...[
            const SizedBox(height: 10),
            _Notice(
              text: answer.message!.pick(arabic),
              color: ShifaColors.info,
              icon: Icons.info_outline_rounded,
            ),
          ],
          if (answer.sections.isEmpty && answer.availableTopics.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              context.tr(
                'المواضيع المتوفرة في هذه النشرة:',
                'Topics available in this label:',
              ),
              style: TextStyle(color: shifaMuted, fontSize: 12.5),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final topic in answer.availableTopics)
                  Chip(
                    label: Text(topic.title.pick(arabic)),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
          for (final section in answer.sections) ...[
            const SizedBox(height: 14),
            Text(
              section.title.pick(arabic),
              style: TextStyle(
                color: shifaDeepGreen,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: ShifaColors.background,
                borderRadius: BorderRadius.circular(12),
                border: const BorderDirectional(
                  start: BorderSide(color: shifaGreen, width: 3),
                ),
              ),
              child: SelectableText(
                section.text,
                // The label is quoted in English, so it reads left to right.
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.left,
                style: const TextStyle(height: 1.55, fontSize: 13.5),
              ),
            ),
            if (section.truncated)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  context.tr(
                    'تم اقتطاع النص الطويل. راجع النشرة الكاملة للمزيد.',
                    'Long text was shortened. See the full label for more.',
                  ),
                  style: TextStyle(color: shifaMuted, fontSize: 12),
                ),
              ),
          ],
          const Divider(height: 26),
          Text(
            context.tr(
              'المصدر: نشرة FDA الرسمية${answer.labelTitle == null ? '' : ' (${answer.labelTitle})'}${answer.labelDate == null ? '' : ' — ${answer.labelDate}'}. بحثنا عن: ${answer.searchedAs}.',
              'Source: official FDA drug label${answer.labelTitle == null ? '' : ' (${answer.labelTitle})'}${answer.labelDate == null ? '' : ' — ${answer.labelDate}'}. Searched as: ${answer.searchedAs}.',
            ),
            style: TextStyle(color: shifaMuted, fontSize: 12, height: 1.5),
          ),
          const SizedBox(height: 4),
          Text(
            answer.disclaimer.pick(arabic),
            style: TextStyle(color: shifaMuted, fontSize: 11.5, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.color, required this.icon});

  final String text;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: color,
              height: 1.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}
