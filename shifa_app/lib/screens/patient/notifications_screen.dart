import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/reminder.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(alert.icon, color: alert.color),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                alert.message(context),
                                style: const TextStyle(
                                  color: shifaInk,
                                  height: 1.5,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: context.tr('التذكيرات', 'Reminders'),
                              onPressed: () =>
                                  Navigator.of(context)
                                      .pushNamed(AppRoutes.patientReminders),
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
      ],
    ),
  );
}
