// Pharmacy applications, complaints, announcements and the activity log.
import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/json_helpers.dart';
import '../../models/platform_labels.dart';
import '../../models/platform_models.dart';
import '../../services/admin_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin/admin_ui.dart';
import '../../widgets/admin_widgets.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/form_dialog.dart';

TextStyle get _muted =>
    TextStyle(color: ShifaColors.textSecondary, fontSize: 12.5);

/// Filter chips above a list that reloads when the filter or an item changes.
class _FilteredList<T> extends StatefulWidget {
  const _FilteredList({
    super.key,
    required this.filters,
    required this.load,
    required this.emptyIcon,
    required this.emptyText,
    required this.item,
  });

  final Map<String, String> filters;
  final Future<List<T>> Function(String filter) load;
  final IconData emptyIcon;
  final String emptyText;
  final Widget Function(BuildContext context, T item, VoidCallback reload) item;

  @override
  State<_FilteredList<T>> createState() => _FilteredListState<T>();
}

class _FilteredListState<T> extends State<_FilteredList<T>> {
  late String _filter = widget.filters.keys.first;
  int _version = 0;

  void _reload() {
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FilterChips<String>(
        options: widget.filters,
        selected: _filter,
        onSelected: (value) => setState(() => _filter = value),
      ),
      const SizedBox(height: ShifaSpacing.sm),
      AsyncSection<List<T>>(
        key: ValueKey('$_filter-$_version'),
        load: () => widget.load(_filter),
        builder: (context, items, _) => items.isEmpty
            ? EmptyState(icon: widget.emptyIcon, title: widget.emptyText)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The page's context outlives a reload; the item's does not.
                  for (final item in items)
                    widget.item(this.context, item, _reload),
                ],
              ),
      ),
    ],
  );
}

class AdminVerificationPage extends StatelessWidget {
  const AdminVerificationPage({super.key});

  Future<void> _decide(
    BuildContext context,
    PharmacyApplication application,
    bool approve,
    VoidCallback reload,
  ) async {
    String? note;
    if (approve) {
      final ok = await confirmAction(
        context,
        title: context.tr('قبول الصيدلية', 'Approve pharmacy'),
        message: context.tr(
          'ستُنشأ «${application.pharmacyName}» وتظهر للمرضى، ويصبح ${application.applicantName} مديرها. تأكدت من رقم الرخصة؟',
          '"${application.pharmacyName}" will be created and shown to patients, with ${application.applicantName} as manager. Did you check the licence number?',
        ),
        confirmLabel: context.tr('تأكيد القبول', 'Confirm approval'),
      );
      if (!ok) return;
    } else {
      note = await askForText(
        context,
        title: context.tr('رفض الطلب', 'Reject application'),
        label: context.tr(
          'سبب الرفض (يظهر لمقدّم الطلب)',
          'Reason (the applicant sees it)',
        ),
        required: true,
        confirmLabel: context.tr('تأكيد الرفض', 'Confirm rejection'),
      );
      if (note == null) return;
    }
    if (!context.mounted) return;
    try {
      await PlatformAdminApi.decideApplication(
        application.id,
        approve: approve,
        note: note,
      );
      reload();
    } catch (error) {
      if (context.mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdminPageHeader(
        title: context.tr('طلبات انضمام الصيدليات', 'Pharmacy applications'),
        subtitle: context.tr(
          'تأكد من رخصة كل صيدلية قبل ظهورها للمرضى.',
          "Check each pharmacy's licence before patients see it.",
        ),
      ),
      _FilteredList<PharmacyApplication>(
        filters: {
          'pending': context.tr('قيد المراجعة', 'Pending'),
          'approved': context.tr('مقبولة', 'Approved'),
          'rejected': context.tr('مرفوضة', 'Rejected'),
        },
        load: PlatformAdminApi.applications,
        emptyIcon: Icons.verified_outlined,
        emptyText: context.tr('لا توجد طلبات.', 'No applications.'),
        item: (context, application, reload) => AdminPanel(
          title: application.pharmacyName,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DetailRow(
                context.tr('رقم الرخصة', 'Licence no.'),
                application.licenseNumber,
              ),
              DetailRow(
                context.tr('العنوان', 'Address'),
                '${application.area} · ${application.address}',
              ),
              DetailRow(
                context.tr('الهاتف', 'Phone'),
                leftToRight(application.phone),
              ),
              DetailRow(
                context.tr('مقدّم الطلب', 'Applicant'),
                '${application.applicantName} (${application.applicantEmail})',
              ),
              DetailRow(
                context.tr('تاريخ الطلب', 'Applied'),
                formatDate(application.createdAt),
              ),
              if (application.reviewNote != null)
                DetailRow(
                  context.tr('ملاحظة', 'Note'),
                  application.reviewNote!,
                ),
              const SizedBox(height: ShifaSpacing.xs),
              if (application.status == 'pending')
                Wrap(
                  spacing: ShifaSpacing.xs,
                  children: [
                    FilledButton.icon(
                      onPressed: () =>
                          _decide(context, application, true, reload),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(context.tr('قبول', 'Approve')),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          _decide(context, application, false, reload),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: Text(context.tr('رفض', 'Reject')),
                    ),
                  ],
                )
              else
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Pill(
                    label: applicationStatusLabel(context, application.status),
                    color: applicationStatusColor(application.status),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

class AdminComplaintsPage extends StatelessWidget {
  const AdminComplaintsPage({super.key});

  Future<void> _handle(
    BuildContext context,
    Complaint complaint,
    VoidCallback reload,
  ) async {
    var status = complaint.status == 'open' ? 'in_progress' : complaint.status;
    var priority = complaint.priority;
    Widget picker(
      String label,
      String value,
      Map<String, String> options,
      ValueChanged<String> onChanged,
    ) => Padding(
      padding: const EdgeInsets.only(bottom: ShifaSpacing.sm),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        items: [
          for (final option in options.entries)
            DropdownMenuItem(value: option.key, child: Text(option.value)),
        ],
        onChanged: (v) => onChanged(v ?? value),
      ),
    );

    final saved = await showFormDialog(
      context,
      title: complaint.subject,
      submitLabel: context.tr('حفظ', 'Save'),
      fields: [
        FieldSpec(
          'reply',
          context.tr('ردّك (يظهر للمريض)', 'Your reply (the patient sees it)'),
          initial: complaint.reply ?? '',
          required: false,
          lines: 4,
          maxLength: 1000,
        ),
      ],
      extra: (context, refresh) => [
        picker(context.tr('الحالة', 'Status'), status, {
          for (final s in const ['open', 'in_progress', 'closed'])
            s: complaintStatusLabel(context, s),
        }, (v) => status = v),
        picker(context.tr('الأولوية', 'Priority'), priority, {
          for (final p in const ['low', 'normal', 'high'])
            p: priorityLabel(context, p),
        }, (v) => priority = v),
      ],
      onSubmit: (values) => PlatformAdminApi.updateComplaint(
        complaint.id,
        status: status,
        priority: priority,
        reply: values['reply']!.isEmpty ? null : values['reply'],
      ),
    );
    if (saved) reload();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdminPageHeader(
        title: context.tr('الشكاوى والدعم', 'Complaints and support'),
        subtitle: context.tr(
          'شكاوى المرضى على الطلبات والصيدليات ومتابعتها حتى الإغلاق.',
          'Complaints about orders and pharmacies, followed until closed.',
        ),
      ),
      _FilteredList<Complaint>(
        filters: {
          'open': context.tr('مفتوحة', 'Open'),
          'in_progress': context.tr('قيد المعالجة', 'In progress'),
          'closed': context.tr('مغلقة', 'Closed'),
        },
        load: PlatformAdminApi.complaints,
        emptyIcon: Icons.support_agent_rounded,
        emptyText: context.tr('لا توجد شكاوى.', 'No complaints.'),
        item: (context, complaint, reload) => AdminPanel(
          title: complaint.subject,
          actions: [
            Pill(
              label: priorityLabel(context, complaint.priority),
              color: complaint.priority == 'high'
                  ? ShifaColors.error
                  : ShifaColors.textSecondary,
            ),
            OutlinedButton(
              onPressed: () => _handle(context, complaint, reload),
              child: Text(context.tr('معالجة', 'Handle')),
            ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(complaint.body),
              const SizedBox(height: ShifaSpacing.xs),
              Text(
                [
                  '${complaint.fromName} (${complaint.fromEmail})',
                  ?complaint.pharmacyName,
                  if (complaint.orderId != null) '#${complaint.orderId}',
                  formatDate(complaint.createdAt),
                ].join(' · '),
                style: _muted,
              ),
              if (complaint.reply != null) ...[
                const SizedBox(height: ShifaSpacing.xs),
                Text(
                  '${context.tr('الرد', 'Reply')}: ${complaint.reply}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
              if (complaint.handlerName != null)
                Text(
                  '${context.tr('المسؤول', 'Owner')}: ${complaint.handlerName}',
                  style: _muted,
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

class AdminAuditLogPage extends StatelessWidget {
  const AdminAuditLogPage({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdminPageHeader(
        title: context.tr('سجل النشاط', 'Activity log'),
        subtitle: context.tr(
          'ماذا فعل مدراء النظام ومتى.',
          'What administrators did, and when.',
        ),
      ),
      _FilteredList<AuditEntry>(
        filters: {
          'all': context.tr('الكل', 'All'),
          'accounts': context.tr('الحسابات', 'Accounts'),
          'pharmacies': context.tr('الصيدليات', 'Pharmacies'),
          'deletions': context.tr('الحذف', 'Deletions'),
        },
        load: PlatformAdminApi.auditLog,
        emptyIcon: Icons.history_rounded,
        emptyText: context.tr('لا توجد سجلات.', 'No entries.'),
        item: (context, entry, _) => SectionCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.history_rounded),
            title: Text(
              '${auditActionLabel(context, entry.action)}: '
              '${entry.action.startsWith('setting_') ? ruleLabel(context, entry.target) : isolated(entry.target)}',
            ),
            subtitle: Text(
              '${entry.actorName} · ${formatDateTime(entry.createdAt)}',
              style: _muted,
            ),
          ),
        ),
      ),
    ],
  );
}

/// Writing an announcement with a preview, and the ones already sent.
class AdminAnnouncementsPage extends StatefulWidget {
  const AdminAnnouncementsPage({super.key});

  @override
  State<AdminAnnouncementsPage> createState() => _AdminAnnouncementsPageState();
}

class _AdminAnnouncementsPageState extends State<AdminAnnouncementsPage> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  String _audience = 'all';
  bool _sending = false;
  int _version = 0;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Map<String, String> _audiences(BuildContext context) => {
    'all': context.tr('الجميع', 'Everyone'),
    'patients': context.tr('المرضى', 'Patients'),
    'pharmacies': context.tr('مدراء الصيدليات', 'Pharmacy managers'),
  };

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      await PlatformAdminApi.sendAnnouncement(
        audience: _audience,
        title: _title.text.trim(),
        body: _body.text.trim(),
      );
      if (!mounted) return;
      showMessage(context, context.tr('أُرسل الإعلان.', 'Announcement sent.'));
      setState(() {
        _title.clear();
        _body.clear();
        _version++;
      });
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _delete(Announcement announcement) async {
    final ok = await confirmAction(
      context,
      title: context.tr('حذف الإعلان', 'Delete announcement'),
      message: context.tr(
        'حذف «${announcement.title}»؟ لن يراه أحد بعدها.',
        'Delete "${announcement.title}"? Nobody will see it any more.',
      ),
      confirmLabel: context.tr('حذف', 'Delete'),
    );
    if (!ok || !mounted) return;
    try {
      await PlatformAdminApi.deleteAnnouncement(announcement.id);
      if (mounted) setState(() => _version++);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdminPageHeader(
        title: context.tr('الإعلانات والتنبيهات', 'Announcements'),
        subtitle: context.tr(
          'رسالة يراها المرضى أو مدراء الصيدليات داخل التطبيق.',
          'A message patients or pharmacy managers see in the app.',
        ),
      ),
      AdminColumns(
        flex: const [3, 2],
        children: [
          AdminPanel(
            title: context.tr('رسالة جديدة', 'New message'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilterChips<String>(
                  options: _audiences(context),
                  selected: _audience,
                  onSelected: (value) => setState(() => _audience = value),
                ),
                const SizedBox(height: ShifaSpacing.sm),
                TextField(
                  controller: _title,
                  maxLength: 80,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: context.tr('العنوان', 'Title'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                TextField(
                  controller: _body,
                  maxLength: 300,
                  maxLines: 4,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: context.tr('نص الرسالة', 'Message'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                FilledButton.icon(
                  onPressed:
                      _sending ||
                          _title.text.trim().isEmpty ||
                          _body.text.trim().isEmpty
                      ? null
                      : _send,
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: Text(context.tr('إرسال', 'Send')),
                ),
              ],
            ),
          ),
          AdminPanel(
            title: context.tr('معاينة', 'Preview'),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.campaign_outlined,
                color: ShifaColors.primary,
              ),
              title: Text(
                _title.text.trim().isEmpty
                    ? context.tr('عنوان الرسالة', 'Message title')
                    : _title.text.trim(),
              ),
              subtitle: Text(
                _body.text.trim().isEmpty
                    ? context.tr('نص الرسالة يظهر هنا.', 'The text shows here.')
                    : _body.text.trim(),
              ),
            ),
          ),
        ],
      ),
      AdminPanel(
        title: context.tr('المرسلة', 'Sent'),
        child: AsyncSection<List<Announcement>>(
          key: ValueKey('announcements-$_version'),
          load: PlatformAdminApi.announcements,
          builder: (context, sent, _) => sent.isEmpty
              ? Text(
                  context.tr('لم ترسل أي إعلان بعد.', 'Nothing sent yet.'),
                  style: _muted,
                )
              : Column(
                  children: [
                    for (final item in sent)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.campaign_outlined),
                        title: Text(item.title),
                        subtitle: Text(
                          '${item.body}\n${_audiences(context)[item.audience] ?? ''} · ${ltr(formatDate(item.createdAt))}',
                        ),
                        trailing: IconButton(
                          tooltip: context.tr('حذف', 'Delete'),
                          onPressed: () => _delete(item),
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    ],
  );
}
