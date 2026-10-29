import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../models/user_profile.dart';
import '../../services/auth_session.dart';
import '../../theme_tokens.dart';
import '../../widgets/navigation/patient_shell.dart';

class PatientAccountScreen extends StatelessWidget {
  const PatientAccountScreen({super.key, this.session});

  final AuthSession? session;

  @override
  Widget build(BuildContext context) {
    final activeSession = session ?? AuthSession.instance;
    return AnimatedBuilder(
      animation: activeSession,
      builder: (context, _) => PatientShell(
        title: 'حسابي',
        selectedIndex: 6,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'حسابي',
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              'إدارة ملفك الشخصي وخدمات حساب المريض.',
              style: TextStyle(color: shifaMuted, height: 1.5),
            ),
            const SizedBox(height: 20),
            _ProfileCard(
              user: activeSession.user,
              status: activeSession.status,
              errorMessage: activeSession.errorMessage,
              onLogin: () => Navigator.of(context).pushNamed(AppRoutes.login),
              onRetry: activeSession.restoreSession,
            ),
            const SizedBox(height: 20),
            LayoutBuilder(
              builder: (context, constraints) {
                final primarySections = <Widget>[
                  const _UnavailableSection(
                    title: 'طلباتي',
                    subtitle: 'عرض الطلبات السابقة ومتابعتها غير متاح حاليًا.',
                    icon: Icons.receipt_long_outlined,
                  ),
                  const _UnavailableSection(
                    title: 'وصفاتي الطبية',
                    subtitle:
                        'لا توجد صفحة أو بيانات وصفات مرتبطة بالحساب حاليًا.',
                    icon: Icons.description_outlined,
                  ),
                ];
                final secondarySections = <Widget>[
                  const _UnavailableSection(
                    title: 'عناوين التوصيل',
                    subtitle: 'إدارة عناوين التوصيل غير متاحة حاليًا.',
                    icon: Icons.location_on_outlined,
                  ),
                  const _LanguageSection(),
                ];

                if (constraints.maxWidth < 700) {
                  return Column(
                    children: [...primarySections, ...secondarySections],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Column(children: primarySections)),
                    const SizedBox(width: 16),
                    Expanded(child: Column(children: secondarySections)),
                  ],
                );
              },
            ),
            const _UnavailableSection(
              title: 'الإعدادات',
              subtitle: 'إعدادات الحساب غير متاحة حاليًا.',
              icon: Icons.settings_outlined,
            ),
            const SizedBox(height: 4),
            OutlinedButton.icon(
              onPressed: activeSession.user == null || activeSession.isBusy
                  ? null
                  : () => _signOut(context, activeSession),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('تسجيل الخروج'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                activeSession.user == null
                    ? 'لا توجد جلسة دخول نشطة على هذا الجهاز.'
                    : 'سيتم حذف رمز الجلسة من التخزين الآمن على هذا الجهاز.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: shifaMuted,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _signOut(BuildContext context, AuthSession session) async {
    try {
      await session.signOut();
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('تم تسجيل الخروج.')));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(session.errorMessage ?? 'تعذّر إنهاء الجلسة.'),
          ),
        );
      }
    }
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.user,
    required this.status,
    required this.errorMessage,
    required this.onLogin,
    required this.onRetry,
  });

  final UserProfile? user;
  final AuthSessionStatus status;
  final String? errorMessage;
  final VoidCallback onLogin;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: Color(0xFFE6EFEA)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF6F0),
                  borderRadius: BorderRadius.circular(17),
                ),
                child: const Icon(
                  Icons.person_outline_rounded,
                  color: shifaGreen,
                  size: 29,
                ),
              ),
              const SizedBox(width: 13),
              const Expanded(
                child: Text(
                  'الملف الشخصي',
                  style: TextStyle(
                    color: shifaInk,
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (user != null) ...[
            _ProfileValue(label: 'الاسم', value: user!.name),
            _ProfileValue(label: 'البريد الإلكتروني', value: user!.email),
            _ProfileValue(label: 'نوع الحساب', value: _roleLabel(user!.role)),
            const SizedBox(height: 4),
            const Text(
              'رقم الهاتف والمدينة غير موجودين في بيانات المستخدم الحالية.',
              style: TextStyle(color: shifaMuted, fontSize: 12, height: 1.5),
            ),
          ] else if (status == AuthSessionStatus.restoring) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            const Text('جارٍ التحقق من جلسة الدخول...'),
          ] else if (status == AuthSessionStatus.error) ...[
            Text(
              errorMessage ?? 'تعذّر التحقق من الجلسة.',
              style: const TextStyle(color: shifaMuted, height: 1.5),
            ),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('إعادة المحاولة'),
            ),
            OutlinedButton.icon(
              onPressed: onLogin,
              icon: const Icon(Icons.login_rounded),
              label: const Text('تسجيل الدخول بحساب آخر'),
            ),
          ] else ...[
            const Text(
              'لا يوجد مستخدم مسجّل الدخول.',
              style: TextStyle(color: shifaMuted, height: 1.5),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: onLogin,
                icon: const Icon(Icons.login_rounded),
                label: const Text('تسجيل الدخول'),
              ),
            ),
          ],
          const SizedBox(height: 10),
          const Text(
            'تعديل الملف الشخصي غير متاح في هذه المرحلة.',
            style: TextStyle(color: shifaMuted, fontSize: 12, height: 1.5),
          ),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: null,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('تعديل الملف الشخصي'),
          ),
        ],
      ),
    ),
  );

  static String _roleLabel(String role) => switch (role) {
    'patient' => 'مريض',
    'pharmacy_admin' => 'مدير صيدلية',
    'platform_admin' => 'مدير النظام',
    _ => role,
  };
}

class _ProfileValue extends StatelessWidget {
  const _ProfileValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 150,
          child: Text(label, style: const TextStyle(color: shifaMuted)),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: shifaInk,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class _UnavailableSection extends StatelessWidget {
  const _UnavailableSection({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 12),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(17),
      side: const BorderSide(color: Color(0xFFE6EFEA)),
    ),
    child: ListTile(
      contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 8),
      leading: Icon(icon, color: shifaGreen),
      title: Text(
        title,
        style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(subtitle, style: const TextStyle(color: shifaMuted)),
      trailing: const Text(
        'غير متاح',
        style: TextStyle(color: shifaMuted, fontSize: 11),
      ),
    ),
  );
}

class _LanguageSection extends StatelessWidget {
  const _LanguageSection();

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 12),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(17),
      side: const BorderSide(color: Color(0xFFE6EFEA)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.language_rounded, color: shifaGreen),
              SizedBox(width: 10),
              Text(
                'لغة التطبيق',
                style: TextStyle(color: shifaInk, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _LanguageChip(label: 'العربية', selected: true),
              _LanguageChip(label: 'English', selected: false),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'العربية هي لغة الواجهة الحالية؛ تبديل اللغة غير مفعّل بعد.',
            style: TextStyle(color: shifaMuted, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    ),
  );
}

class _LanguageChip extends StatelessWidget {
  const _LanguageChip({required this.label, required this.selected});

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) => Chip(
    label: Text(label),
    avatar: Icon(
      selected ? Icons.check_circle_rounded : Icons.language_rounded,
      size: 17,
    ),
    backgroundColor: selected ? const Color(0xFFEAF6F0) : Colors.white,
    side: BorderSide(
      color: selected ? const Color(0xFFC8E7D6) : const Color(0xFFE6EFEA),
    ),
    labelStyle: TextStyle(
      color: selected ? shifaDeepGreen : shifaMuted,
      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
    ),
  );
}
