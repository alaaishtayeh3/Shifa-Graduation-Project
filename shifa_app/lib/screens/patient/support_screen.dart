import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/json_helpers.dart';
import '../../models/platform_labels.dart';
import '../../models/platform_models.dart';
import '../../services/platform_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/form_dialog.dart';
import '../../widgets/navigation/patient_shell.dart';

/// Asks the patient what is wrong and sends it to the platform. True once sent.
/// With [orderId] the complaint is about that order.
Future<bool> sendComplaintDialog(BuildContext context, {int? orderId}) async {
  final sent = await showFormDialog(
    context,
    title: orderId == null
        ? context.tr('شكوى جديدة', 'New complaint')
        : context.tr('شكوى على الطلب #$orderId', 'Complaint about #$orderId'),
    submitLabel: context.tr('إرسال', 'Send'),
    fields: [
      FieldSpec(
        'subject',
        context.tr('الموضوع', 'Subject'),
        maxLength: 120,
      ),
      FieldSpec(
        'body',
        context.tr('ماذا حدث؟', 'What happened?'),
        lines: 4,
        maxLength: 1000,
      ),
    ],
    onSubmit: (values) => PlatformApi.sendComplaint(
      subject: values['subject']!,
      body: values['body']!,
      orderId: orderId,
    ),
  );
  if (sent && context.mounted) {
    showMessage(
      context,
      context.tr(
        'وصلت شكواك. تجد الرد في «الشكاوى والدعم».',
        'Your complaint was sent. The reply appears under Help and complaints.',
      ),
    );
  }
  return sent;
}

/// The patient's complaints and the platform's replies.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  int _version = 0;

  Future<void> _new() async {
    if (await sendComplaintDialog(context) && mounted) {
      setState(() => _version++);
    }
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('الشكاوى والدعم', 'Help and complaints'),
    selectedIndex: 6,
    child: AuthGate(
      roles: const {'patient'},
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeading(
            title: context.tr('الشكاوى والدعم', 'Help and complaints'),
            subtitle: context.tr(
              'تصل شكواك إلى إدارة المنصة. للحالات الطارئة اتصل بالإسعاف 101.',
              'Complaints go to the platform team. In an emergency call 101.',
            ),
            trailing: FilledButton.icon(
              onPressed: _new,
              icon: const Icon(Icons.add_rounded),
              label: Text(context.tr('شكوى جديدة', 'New')),
            ),
          ),
          AsyncSection<List<Complaint>>(
            key: ValueKey('complaints-$_version'),
            load: PlatformApi.myComplaints,
            builder: (context, complaints, _) => complaints.isEmpty
                ? EmptyState(
                    icon: Icons.support_agent_rounded,
                    title: context.tr(
                      'لم ترسل أي شكوى.',
                      'You have not sent any complaint.',
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final complaint in complaints)
                        SectionCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      complaint.subject,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  StatusChip(
                                    label: complaintStatusLabel(
                                      context,
                                      complaint.status,
                                    ),
                                    color: complaintStatusColor(
                                      complaint.status,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: ShifaSpacing.xs),
                              Text(complaint.body),
                              Text(
                                [
                                  ?complaint.pharmacyName,
                                  if (complaint.orderId != null)
                                    '#${complaint.orderId}',
                                  formatDate(complaint.createdAt),
                                ].join(' · '),
                                style: TextStyle(
                                  color: ShifaColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                              if (complaint.reply != null) ...[
                                const Divider(),
                                Text(
                                  '${context.tr('رد الإدارة', 'Reply')}: ${complaint.reply}',
                                  style: const TextStyle(height: 1.5),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    ),
  );
}
