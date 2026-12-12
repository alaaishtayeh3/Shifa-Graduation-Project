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

/// A pharmacist asking to add their pharmacy, and what became of the request.
class PharmacyApplicationScreen extends StatefulWidget {
  const PharmacyApplicationScreen({super.key});

  @override
  State<PharmacyApplicationScreen> createState() =>
      _PharmacyApplicationScreenState();
}

class _PharmacyApplicationScreenState extends State<PharmacyApplicationScreen> {
  int _version = 0;

  Future<void> _apply() async {
    final sent = await showFormDialog(
      context,
      title: context.tr('طلب انضمام صيدلية', 'Pharmacy application'),
      submitLabel: context.tr('إرسال الطلب', 'Send'),
      fields: [
        FieldSpec('pharmacyName', context.tr('اسم الصيدلية', 'Pharmacy name')),
        FieldSpec('area', context.tr('المدينة أو المنطقة', 'City or area')),
        FieldSpec('address', context.tr('العنوان', 'Address')),
        FieldSpec(
          'phone',
          context.tr('هاتف الصيدلية', 'Pharmacy phone'),
          keyboard: TextInputType.phone,
          leftToRight: true,
        ),
        FieldSpec(
          'licenseNumber',
          context.tr('رقم رخصة الصيدلية', 'Pharmacy licence number'),
          leftToRight: true,
        ),
      ],
      onSubmit: PlatformApi.apply,
    );
    if (sent && mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('سجّل صيدليتك', 'Register your pharmacy'),
    selectedIndex: 6,
    child: AuthGate(
      roles: const {'patient'},
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeading(
            title: context.tr('سجّل صيدليتك', 'Register your pharmacy'),
            subtitle: context.tr(
              'للصيادلة أصحاب الصيدليات. تراجع الإدارة الرخصة، وعند القبول يصبح هذا الحساب مدير الصيدلية.',
              'For pharmacy owners. The team checks the licence; once approved, this account manages the pharmacy.',
            ),
          ),
          AsyncSection<List<PharmacyApplication>>(
            key: ValueKey('applications-$_version'),
            load: PlatformApi.myApplications,
            builder: (context, applications, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final application in applications)
                  SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                application.pharmacyName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            StatusChip(
                              label: applicationStatusLabel(
                                context,
                                application.status,
                              ),
                              color: applicationStatusColor(application.status),
                            ),
                          ],
                        ),
                        const SizedBox(height: ShifaSpacing.xs),
                        Text(
                          '${application.area} · ${formatDate(application.createdAt)}',
                          style: TextStyle(color: ShifaColors.textSecondary),
                        ),
                        if (application.reviewNote != null)
                          Text(application.reviewNote!),
                        if (application.status == 'approved')
                          Text(
                            context.tr(
                              'سجّل الخروج ثم ادخل من «دخول الإدارة والصيدليات» لتفتح لوحة صيدليتك.',
                              'Sign out, then use the staff sign-in to open your pharmacy dashboard.',
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                      ],
                    ),
                  ),
                if (!applications.any((a) => a.status != 'rejected'))
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.icon(
                      onPressed: _apply,
                      icon: const Icon(Icons.add_business_outlined),
                      label: Text(context.tr('قدّم طلبًا', 'Apply')),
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
