import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/home_medicine.dart';
import '../../models/reminder.dart';
import '../../services/auth_session.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/announcement_list.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// Patient alerts currently provided by the reminders/alerts API.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('التنبيهات', 'Notifications'),
    selectedIndex: 11,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('تنبيهاتك الصحية', 'Your health alerts'),
          subtitle: context.tr(
            'تنبيهات الجرعات ومخزون أدويتك.',
            'Dose and medication supply alerts.',
          ),
          trailing: TextButton.icon(
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.patientReminders),
            icon: const Icon(Icons.alarm_outlined),
            label: Text(context.tr('التذكيرات', 'Reminders')),
          ),
        ),
        const AnnouncementList(),
        AsyncSection<List<PatientAlert>>(
          load: RemindersApi.alerts,
          builder: (context, alerts, reload) => alerts.isEmpty
              ? SectionCard(
                  child: Column(
                    children: [
                      const Icon(
                        Icons.notifications_active_outlined,
                        color: shifaGreen,
                        size: 36,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.tr(
                          'لا توجد تنبيهات الآن.',
                          'You are all caught up.',
                        ),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    for (final alert in alerts)
                      SectionCard(
                        child: Row(
                          children: [
                            Icon(alert.icon, color: alert.color),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                alert.message(context),
                                style: TextStyle(color: shifaInk, height: 1.5),
                              ),
                            ),
                            IconButton(
                              tooltip: alert.isAboutHomeBox
                                  ? context.tr('صندوق أدويتي', 'My medicine box')
                                  : alert.isAboutVaccines
                                  ? context.tr('تطعيمات الأطفال', 'Child vaccinations')
                                  : alert.isAvailability
                                  ? context.tr('عرض الدواء', 'View the medicine')
                                  : context.tr('التذكيرات', 'Reminders'),
                              onPressed: () => Navigator.of(context).pushNamed(
                                alert.isAboutHomeBox
                                    ? AppRoutes.patientHomeMedicines
                                    : alert.isAboutVaccines
                                    ? AppRoutes.patientVaccinations
                                    : alert.isAvailability
                                    ? AppRoutes.patientMedicines
                                    : AppRoutes.patientReminders,
                                arguments: alert.isAvailability
                                    ? alert.medicineName
                                    : null,
                              ),
                              icon: const Icon(
                                Icons.arrow_forward_rounded,
                                color: shifaGreen,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        if (AuthSession.instance.user != null) const _WatchedMedicines(),
      ],
    ),
  );
}

/// The medicines the person asked to be told about, with a way to stop.
class _WatchedMedicines extends StatefulWidget {
  const _WatchedMedicines();

  @override
  State<_WatchedMedicines> createState() => _WatchedMedicinesState();
}

class _WatchedMedicinesState extends State<_WatchedMedicines> {
  int _version = 0;

  Future<void> _stop(MedicineWatch watch) async {
    try {
      await WatchesApi.unwatch(watch.medicineId.toString());
      if (mounted) setState(() => _version++);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => AsyncSection<List<MedicineWatch>>(
    key: ValueKey('watches$_version'),
    load: WatchesApi.list,
    errorBuilder: (context, error, reload) => const SizedBox.shrink(),
    builder: (context, watches, _) {
      if (watches.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: ShifaSpacing.sm, bottom: ShifaSpacing.xs),
            child: Text(
              context.tr('أدوية تنتظر توفرها', 'Medicines you are waiting for'),
              style: TextStyle(color: ShifaColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
          for (final watch in watches)
            SectionCard(
              child: Row(
                children: [
                  Icon(
                    watch.available ? Icons.check_circle_outline_rounded : Icons.hourglass_empty_rounded,
                    color: watch.available ? ShifaColors.success : ShifaColors.textSecondary,
                  ),
                  const SizedBox(width: ShifaSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          watch.strength == null ? watch.name : '${watch.name} ${watch.strength}',
                          style: TextStyle(color: ShifaColors.textPrimary, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          watch.available
                              ? context.tr('متوفر الآن', 'In stock now')
                              : context.tr('غير متوفر بعد', 'Not in stock yet'),
                          style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => _stop(watch),
                    child: Text(context.tr('إيقاف', 'Stop')),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}
