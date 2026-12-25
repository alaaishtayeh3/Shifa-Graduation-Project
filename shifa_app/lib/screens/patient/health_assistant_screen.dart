import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/health_chat.dart';
import '../../services/patient_api.dart';
import '../../widgets/assistant_chat.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// A chat about everyday health: symptoms, home care, herbs, medicines and vaccines.
/// The answers come from the server, which talks to the model; nothing here is medical text.
class HealthAssistantScreen extends StatefulWidget {
  const HealthAssistantScreen({super.key});

  @override
  State<HealthAssistantScreen> createState() => _HealthAssistantScreenState();
}

class _HealthAssistantScreenState extends State<HealthAssistantScreen> {
  final _chat = GlobalKey<AssistantChatState>();
  late final Future<HealthAssistantStatus> _status =
      HealthAssistantApi.status();
  int _turns = 0;
  bool _sending = false;

  static const _suggestions = <(String, String)>[
    (
      'عندي صداع منذ يومين، ماذا أفعل؟',
      'I have had a headache for two days. What can I do?',
    ),
    ('هل ينفع الزنجبيل مع الزكام؟', 'Does ginger help with a cold?'),
    ('ما الأعشاب التي تساعد على النوم؟', 'Which herbs help with sleep?'),
    (
      'متى أراجع الطبيب إذا ارتفعت حرارة طفلي؟',
      'When should I see a doctor if my child has a fever?',
    ),
    (
      'ما الأطعمة المفيدة لمريض الضغط؟',
      'Which foods are good for high blood pressure?',
    ),
    (
      'ما الأعراض الجانبية الشائعة بعد لقاح الأطفال؟',
      'What are common side effects after childhood vaccines?',
    ),
  ];

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('المساعد الصحي', 'Health assistant'),
    selectedIndex: 17,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('المساعد الصحي', 'Health assistant'),
          subtitle: context.tr(
            'اسأل عن الأعراض الشائعة والعناية المنزلية والأعشاب والأدوية والتطعيمات، بلغة بسيطة.',
            'Ask about common symptoms, home care, herbs, medicines and vaccines, in simple language.',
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
                HealthAssistantApi.chat(turns, language: language),
            suggestions: _suggestions,
            status: _status,
            demoNotice: (
              'نسخة تجريبية: المساعد لم يُربط بنموذج ذكاء اصطناعي بعد، فالردود هنا ثابتة.',
              'Demo version: the assistant is not connected to an AI model yet, so replies here are fixed.',
            ),
            safetyNotice: (
              'معلومات عامة للتوعية، لا تغني عن الطبيب أو الصيدلي ولا تشخّص حالتك. في الطوارئ اتصل بالإسعاف 101.',
              'General information only. It does not replace a doctor or pharmacist and does not diagnose. In an emergency call 101.',
            ),
            onChanged: (turns, sending) => setState(() {
              _turns = turns;
              _sending = sending;
            }),
            footer: Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: () =>
                    Navigator.of(context)
                        .pushNamed(AppRoutes.patientPharmacies),
                icon: const Icon(Icons.local_pharmacy_outlined),
                label: Text(
                  context.tr('اسأل صيدليًا من شفاء', 'Ask a Shifa pharmacist'),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
