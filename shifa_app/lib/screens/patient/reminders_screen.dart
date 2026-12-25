import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/reminder.dart';
import '../../services/dose_reminder.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';
import 'reminder_form.dart';

/// Medication reminders: today's doses, alerts, and the list of reminders.
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  // Changing the version gives every section a new key, so all of them load again.
  int _version = 0;

  void _refresh() => setState(() => _version++);

  Future<void> _add() async {
    if (await showReminderForm(context) && mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('تذكير الأدوية', 'Medication reminders'),
    selectedIndex: 9,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('تذكير الأدوية', 'Medication reminders'),
          subtitle: context.tr(
            'أضف أدويتك وأوقات جرعاتها، وسجّل ما تناولته، وسننبّهك عند قرب نفاد الدواء.',
            'Add your medicines and dose times, record what you took, and we warn you when a medicine is running out.',
          ),
          trailing: FilledButton.icon(
            onPressed: _add,
            icon: const Icon(Icons.add_alarm_rounded),
            label: Text(context.tr('تذكير جديد', 'New')),
          ),
        ),
        AuthGate(
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _NotificationSwitch(),
              _AlertsSection(key: ValueKey('alerts$_version')),
              _TodaySection(
                key: ValueKey('today$_version'),
                onChanged: _refresh,
              ),
              _ListSection(
                key: ValueKey('list$_version'),
                onChanged: _refresh,
                onAdd: _add,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10, top: 4),
    child: Text(
      text,
      style: TextStyle(
        color: shifaInk,
        fontWeight: FontWeight.w800,
        fontSize: 17,
      ),
    ),
  );
}

class _AlertsSection extends StatelessWidget {
  const _AlertsSection({super.key});

  @override
  Widget build(BuildContext context) => AsyncSection<List<PatientAlert>>(
    load: RemindersApi.alerts,
    builder: (context, alerts, _) {
      if (alerts.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionTitle(context.tr('تنبيهات', 'Alerts')),
          for (final alert in alerts)
            SectionCard(
              margin: const EdgeInsets.only(bottom: 8),
              color: alert.color.withValues(alpha: 0.07),
              borderColor: alert.color.withValues(alpha: 0.3),
              child: Row(
                children: [
                  Icon(alert.icon, color: alert.color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      alert.message(context),
                      style: TextStyle(
                        color: alert.color,
                        fontWeight: FontWeight.w700,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
        ],
      );
    },
  );
}

class _TodaySection extends StatelessWidget {
  const _TodaySection({super.key, required this.onChanged});

  final VoidCallback onChanged;

  Future<void> _log(BuildContext context, TodayDose dose, String status) async {
    try {
      await RemindersApi.logDose(
        dose.scheduleId,
        time: dose.time,
        status: status,
      );
      if (context.mounted) onChanged();
    } catch (error) {
      if (context.mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) =>
      AsyncSection<({String date, List<TodayDose> doses})>(
        load: RemindersApi.today,
        builder: (context, today, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionTitle(context.tr('جرعات اليوم', "Today's doses")),
            if (today.doses.isEmpty)
              SectionCard(
                child: Text(
                  context.tr(
                    'لا توجد جرعات مجدولة اليوم.',
                    'No doses are scheduled for today.',
                  ),
                  style: TextStyle(color: shifaMuted),
                ),
              ),
            for (final dose in today.doses)
              _DoseTile(
                dose: dose,
                onLog: (status) => _log(context, dose, status),
              ),
            const SizedBox(height: 10),
          ],
        ),
      );
}

class _DoseTile extends StatelessWidget {
  const _DoseTile({required this.dose, required this.onLog});

  final TodayDose dose;
  final ValueChanged<String> onLog;

  @override
  Widget build(BuildContext context) {
    final taken = dose.status == 'taken';
    final skipped = dose.status == 'skipped';
    final color = taken
        ? ShifaColors.success
        : skipped
        ? shifaMuted
        : dose.overdue
        ? ShifaColors.warning
        : ShifaColors.info;
    return SectionCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 64,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              dose.time,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dose.medicineName,
                  style: TextStyle(
                    color: shifaInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (dose.dosage != null)
                  Text(
                    dose.dosage!,
                    style: TextStyle(color: shifaMuted, fontSize: 12.5),
                  ),
                const SizedBox(height: 2),
                Text(
                  taken
                      ? context.tr('تم تناولها', 'Taken')
                      : skipped
                      ? context.tr('تم تخطّيها', 'Skipped')
                      : dose.overdue
                      ? context.tr('فاتت — لم تُسجَّل', 'Missed — not recorded')
                      : context.tr('قادمة', 'Coming up'),
                  style: TextStyle(
                    color: color,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (taken)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Icon(Icons.check_circle_rounded, color: color, size: 28),
            )
          else ...[
            IconButton.filledTonal(
              tooltip: context.tr('تناولتها', 'I took it'),
              onPressed: () => onLog('taken'),
              icon: const Icon(Icons.check_rounded),
            ),
            if (!skipped)
              IconButton(
                tooltip: context.tr('تخطّي', 'Skip'),
                onPressed: () => onLog('skipped'),
                icon: const Icon(Icons.skip_next_rounded),
                color: shifaMuted,
              ),
          ],
        ],
      ),
    );
  }
}

class _ListSection extends StatelessWidget {
  const _ListSection({super.key, required this.onChanged, required this.onAdd});

  final VoidCallback onChanged;
  final VoidCallback onAdd;

  Future<void> _toggle(BuildContext context, Reminder reminder) async {
    try {
      await RemindersApi.update(reminder.id, {'active': !reminder.active});
      if (context.mounted) onChanged();
    } catch (error) {
      if (context.mounted) showError(context, error);
    }
  }

  Future<void> _edit(BuildContext context, Reminder reminder) async {
    if (await showReminderForm(context, existing: reminder) && context.mounted) {
      onChanged();
    }
  }

  Future<void> _delete(BuildContext context, Reminder reminder) async {
    final ok = await confirmAction(
      context,
      title: context.tr('حذف التذكير', 'Delete reminder'),
      message: context.tr(
        'حذف تذكير ${reminder.medicineName}؟',
        'Delete the reminder for ${reminder.medicineName}?',
      ),
      confirmLabel: context.tr('حذف', 'Delete'),
    );
    if (!ok || !context.mounted) return;
    try {
      await RemindersApi.delete(reminder.id);
      if (context.mounted) onChanged();
    } catch (error) {
      if (context.mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => AsyncSection<List<Reminder>>(
    load: RemindersApi.list,
    builder: (context, reminders, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(context.tr('كل تذكيراتي', 'All my reminders')),
        if (reminders.isEmpty)
          SectionCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                const Icon(Icons.alarm_outlined, color: shifaGreen, size: 38),
                const SizedBox(height: 10),
                Text(
                  context.tr(
                    'لم تضف أي تذكير بعد.',
                    "You haven't added any reminder yet.",
                  ),
                  style: TextStyle(color: shifaMuted),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add_alarm_rounded),
                  label: Text(
                    context.tr('أضف أول تذكير', 'Add your first reminder'),
                  ),
                ),
              ],
            ),
          ),
        for (final reminder in reminders)
          SectionCard(
            margin: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        reminder.medicineName,
                        style: TextStyle(
                          color: reminder.active ? shifaInk : shifaMuted,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    if (!reminder.active)
                      StatusChip(
                        label: context.tr('متوقف', 'Paused'),
                        color: shifaMuted,
                      ),
                  ],
                ),
                if (reminder.dosage != null)
                  Text(reminder.dosage!, style: TextStyle(color: shifaMuted)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final time in reminder.times)
                      Chip(
                        label: Text(time, textDirection: TextDirection.ltr),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 14,
                  children: [
                    if (reminder.dosesRemaining != null)
                      Text(
                        context.tr(
                          'المتبقي: ${reminder.dosesRemaining} جرعة',
                          'Left: ${reminder.dosesRemaining} dose(s)',
                        ),
                        style: TextStyle(color: shifaMuted, fontSize: 12.5),
                      ),
                    if (reminder.endDate != null)
                      Text(
                        context.tr(
                          'ينتهي: ${reminder.endDate}',
                          'Ends: ${reminder.endDate}',
                        ),
                        style: TextStyle(color: shifaMuted, fontSize: 12.5),
                      ),
                  ],
                ),
                Wrap(
                  spacing: 4,
                  children: [
                    TextButton.icon(
                      onPressed: () => _edit(context, reminder),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(context.tr('تعديل', 'Edit')),
                    ),
                    TextButton.icon(
                      onPressed: () => _toggle(context, reminder),
                      icon: Icon(
                        reminder.active
                            ? Icons.pause_circle_outline
                            : Icons.play_circle_outline,
                        size: 18,
                      ),
                      label: Text(
                        reminder.active
                            ? context.tr('إيقاف مؤقت', 'Pause')
                            : context.tr('استئناف', 'Resume'),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _delete(context, reminder),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: Text(context.tr('حذف', 'Delete')),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Turns browser notifications for due doses on and off.
class _NotificationSwitch extends StatelessWidget {
  const _NotificationSwitch();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: DoseReminder.instance,
    builder: (context, _) {
      final reminder = DoseReminder.instance;
      return SectionCard(
        padding: EdgeInsets.zero,
        child: SwitchListTile(
          secondary: const Icon(Icons.notifications_active_outlined),
          title: Text(
            context.tr('نبّهني وقت الجرعة', 'Notify me when a dose is due'),
          ),
          subtitle: Text(
            reminder.isSupported
                ? context.tr(
                    'تنبيه من المتصفح، ويعمل فقط والتطبيق مفتوح.',
                    'A browser notification. It only works while the app is open.',
                  )
                : context.tr(
                    'إشعارات الهاتف غير مدعومة بعد.',
                    'Phone notifications are not supported yet.',
                  ),
          ),
          value: reminder.enabled,
          onChanged: !reminder.isSupported
              ? null
              : (value) async {
                  final done = await reminder.setEnabled(value);
                  if (!done && context.mounted) {
                    showMessage(
                      context,
                      context.tr(
                        'المتصفح لم يسمح بالإشعارات.',
                        'The browser did not allow notifications.',
                      ),
                    );
                  }
                },
        ),
      );
    },
  );
}
