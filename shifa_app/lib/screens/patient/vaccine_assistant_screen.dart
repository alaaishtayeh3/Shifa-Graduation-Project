import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/health_chat.dart';
import '../../models/vaccination.dart';
import '../../services/patient_api.dart';
import '../../widgets/assistant_chat.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// The vaccine assistant for one child. The server tells the model the child's age and
/// vaccination schedule (never the name), so parents can ask what is next, what a vaccine
/// protects against, what to expect afterwards, or what to do about a missed dose.
class VaccineAssistantScreen extends StatefulWidget {
  const VaccineAssistantScreen({
    super.key,
    required this.child,
    this.officialSchedule = false,
  });

  final Child child;

  /// Whether the schedule is the official one; if not, the page says so.
  final bool officialSchedule;

  @override
  State<VaccineAssistantScreen> createState() => _VaccineAssistantScreenState();
}

class _VaccineAssistantScreenState extends State<VaccineAssistantScreen> {
  final _chat = GlobalKey<AssistantChatState>();
  late final Future<HealthAssistantStatus> _status =
      HealthAssistantApi.status();
  int _turns = 0;
  bool _sending = false;

  static const _suggestions = <(String, String)>[
    (
      'ما التطعيم القادم لطفلي ومتى؟',
      "What is my child's next vaccine, and when?",
    ),
    (
      'فاتنا موعد تطعيم، ماذا نفعل؟',
      'We missed a vaccine date. What should we do?',
    ),
    (
      'ما الأعراض الطبيعية بعد التطعيم؟',
      'What reactions are normal after a vaccine?',
    ),
    (
      'هل يمكن تطعيمه وهو مصاب بزكام خفيف؟',
      'Can my child be vaccinated with a mild cold?',
    ),
    (
      'متى أراجع الطبيب بعد التطعيم؟',
      'When should I see a doctor after a vaccine?',
    ),
    ('ممّ يحمي لقاح الحصبة؟', 'What does the measles vaccine protect against?'),
  ];

  @override
  Widget build(BuildContext context) {
    final name = widget.child.name;
    return PatientShell(
      title: context.tr('مساعد التطعيمات', 'Vaccine assistant'),
      selectedIndex: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeading(
            title: context.tr('مساعد التطعيمات', 'Vaccine assistant'),
            subtitle: context.tr(
              'اسأل عن تطعيمات $name: الجرعة القادمة، الأعراض بعد اللقاح، أو موعد فاتكم. المساعد يعرف عمر الطفل وجدوله.',
              "Ask about $name's vaccines: the next dose, reactions after a vaccine, or a missed date. The assistant knows the child's age and schedule.",
            ),
            trailing: _turns == 0
                ? null
                : TextButton.icon(
                    onPressed: _sending
                        ? null
                        : () => _chat.currentState?.restart(),
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(context.tr('محادثة جديدة', 'New chat')),
                  ),
          ),
          AuthGate(
            builder: (context) => AssistantChat(
              key: _chat,
              ask: (turns, language) =>
                  ChildrenApi.ask(widget.child.id, turns, language: language),
              suggestions: _suggestions,
              status: _status,
              demoNotice: (
                'نسخة تجريبية: المساعد لم يُربط بنموذج ذكاء اصطناعي بعد، فالردود هنا ثابتة.',
                'Demo version: the assistant is not connected to an AI model yet, so replies here are fixed.',
              ),
              safetyNotice: (
                'معلومات عامة للتوعية ولا تغني عن طبيب الأطفال. إذا ظهرت صعوبة في التنفس أو تورم في الوجه أو تشنجات بعد التطعيم، اتصل بالإسعاف 101 فورًا.',
                'General information only; it does not replace a paediatrician. If breathing trouble, a swollen face or a seizure follows a vaccine, call an ambulance on 101 at once.',
              ),
              extraNotice: widget.officialSchedule
                  ? null
                  : (
                      'المواعيد مبنية على جدول مرجعي وليس الجدول الرسمي لوزارة الصحة الفلسطينية: تأكد منها مع طبيب الأطفال أو مركز الأمومة والطفولة.',
                      "Dates come from a reference schedule, not the official Palestinian Ministry of Health one: confirm them with your paediatrician or the maternal and child health centre.",
                    ),
              onChanged: (turns, sending) => setState(() {
                _turns = turns;
                _sending = sending;
              }),
              footer: Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.vaccines_outlined),
                  label: Text(
                    context.tr(
                      'العودة إلى جدول التطعيمات',
                      'Back to the schedule',
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
