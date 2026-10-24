import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../theme_tokens.dart';
import '../../widgets/navigation/patient_shell.dart';
import '../../widgets/sample_badge.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) => PatientShell(
    title: 'تسجيل الدخول',
    selectedIndex: 6,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: Card(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: Color(0xFFE9F0EC)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  alignment: Alignment.center,
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF6F0),
                    borderRadius: BorderRadius.circular(19),
                  ),
                  child: const Icon(
                    Icons.person_outline_rounded,
                    color: shifaGreen,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'مرحباً بك في شفاء',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'واجهة الدخول غير مفعّلة في هذه المرحلة.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: shifaMuted),
                ),
                const SizedBox(height: 16),
                const Align(alignment: Alignment.center, child: SampleBadge()),
                const SizedBox(height: 22),
                const TextField(
                  decoration: InputDecoration(
                    labelText: 'البريد الإلكتروني (عرض فقط)',
                    border: OutlineInputBorder(),
                  ),
                  enabled: false,
                ),
                const SizedBox(height: 12),
                const TextField(
                  decoration: InputDecoration(
                    labelText: 'كلمة المرور (عرض فقط)',
                    border: OutlineInputBorder(),
                  ),
                  enabled: false,
                  obscureText: true,
                ),
                const SizedBox(height: 18),
                const Text(
                  'روابط معاينة الواجهات',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: shifaInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'هذه الروابط تفتح معاينات فقط؛ لا يوجد تسجيل دخول حقيقي أو تحقق من الصلاحيات.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: shifaMuted,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () =>
                      Navigator.of(context)
                          .pushReplacementNamed(AppRoutes.patientHome),
                  icon: const Icon(Icons.person_outline_rounded),
                  label: const Text('معاينة واجهة المستخدم (User)'),
                ),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  onPressed: () =>
                      Navigator.of(context)
                          .pushNamed(AppRoutes.pharmacyAdminDashboard),
                  icon: const Icon(Icons.local_pharmacy_outlined),
                  label: const Text('معاينة مدير الصيدلية (Pharmacy Manager)'),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () =>
                      Navigator.of(context)
                          .pushNamed(AppRoutes.platformAdminOverview),
                  icon: const Icon(Icons.admin_panel_settings_outlined),
                  label: const Text(
                    'معاينة مدير النظام (System Administrator)',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
