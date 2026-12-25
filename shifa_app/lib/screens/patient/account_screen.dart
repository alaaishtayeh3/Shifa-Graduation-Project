import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/user_profile.dart';
import '../../services/app_theme.dart';
import '../../services/auth_session.dart';
import '../../services/cart_store.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';
import 'addresses_screen.dart';
import 'change_password_screen.dart';
import 'notification_preferences_screen.dart';
import 'personal_information_screen.dart';

class PatientAccountScreen extends StatelessWidget {
  const PatientAccountScreen({super.key, this.session});

  final AuthSession? session;

  @override
  Widget build(BuildContext context) {
    final activeSession = session ?? AuthSession.instance;
    return AnimatedBuilder(
      animation: activeSession,
      builder: (context, _) => PatientShell(
        title: context.tr('حسابي', 'My account'),
        selectedIndex: 6,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr('حسابي', 'My account'),
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              context.tr(
                'إدارة ملفك الشخصي وخدمات حساب المريض.',
                'Manage your profile and your patient services.',
              ),
              style: TextStyle(color: shifaMuted, height: 1.5),
            ),
            const SizedBox(height: 20),
            _ProfileCard(
              user: activeSession.user,
              status: activeSession.status,
              errorMessage: activeSession.errorMessage,
              onLogin: () => Navigator.of(context).pushNamed(AppRoutes.login),
              onRegister: () =>
                  Navigator.of(context).pushNamed(AppRoutes.register),
              onRetry: activeSession.restoreSession,
              onEdit: activeSession.user == null
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            PersonalInformationScreen(session: activeSession),
                      ),
                    ),
            ),
            const SizedBox(height: 20),
            if (activeSession.user != null &&
                activeSession.user!.role != 'patient') ...[
              _AdminLink(role: activeSession.user!.role),
              const SizedBox(height: 12),
            ],
            LayoutBuilder(
              builder: (context, constraints) {
                final primarySections = <Widget>[
                  _GroupHeading(
                    context.tr('الطلبات والوصفات', 'Orders and prescriptions'),
                  ),
                  _LinkSection(
                    title: context.tr('طلباتي', 'My orders'),
                    subtitle: context.tr(
                      'تابع حالة طلباتك وتفاصيلها.',
                      'Follow the status and details of your orders.',
                    ),
                    icon: Icons.receipt_long_outlined,
                    route: AppRoutes.patientOrders,
                  ),
                  _LinkSection(
                    title: context.tr('وصفاتي الطبية', 'My prescriptions'),
                    subtitle: context.tr(
                      'ترفع الوصفة وتتابع مراجعتها من صفحة الطلب الذي يحتاجها.',
                      'You upload a prescription and follow its review from the order that needs it.',
                    ),
                    icon: Icons.description_outlined,
                    route: AppRoutes.patientOrders,
                  ),
                ];
                final secondarySections = <Widget>[
                  _GroupHeading(context.tr('ملفي الشخصي', 'Personal account')),
                  if (activeSession.user != null)
                    _LinkSection(
                      title: context.tr(
                        'المعلومات الشخصية',
                        'Personal information',
                      ),
                      subtitle: context.tr(
                        'استعرض وحدّث البيانات الشخصية المتاحة.',
                        'View and update the personal information supported by your account.',
                      ),
                      icon: Icons.badge_outlined,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              PersonalInformationScreen(session: activeSession),
                        ),
                      ),
                    ),
                  _GroupHeading(
                    context.tr(
                      'التوصيل والتنبيهات',
                      'Delivery and notifications',
                    ),
                  ),
                  if (activeSession.user != null)
                    _LinkSection(
                      title: context.tr('عناوين التوصيل', 'Delivery addresses'),
                      subtitle: context.tr(
                        'أضف عناوينك وحدّثها واختر العنوان الافتراضي.',
                        'Add, update, and choose your default delivery address.',
                      ),
                      icon: Icons.location_on_outlined,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AddressesScreen(),
                        ),
                      ),
                    )
                  else
                    _UnavailableSection(
                      title: context.tr('عناوين التوصيل', 'Delivery addresses'),
                      subtitle: context.tr(
                        'سجّل الدخول لإدارة عناوينك.',
                        'Sign in to manage your delivery addresses.',
                      ),
                      icon: Icons.location_on_outlined,
                    ),
                  _LinkSection(
                    title: context.tr('الأدوية المفضلة', 'Favorite medicines'),
                    subtitle: context.tr(
                      'محفوظة على هذا الجهاز.',
                      'Saved on this device.',
                    ),
                    icon: Icons.favorite_border_rounded,
                    route: AppRoutes.patientFavorites,
                  ),
                  if (activeSession.user != null)
                    _LinkSection(
                      title: context.tr(
                        'إعدادات التنبيهات',
                        'Notification preferences',
                      ),
                      subtitle: context.tr(
                        'تحكم بتنبيهات الطلبات والأدوية والعروض.',
                        'Choose which order, medicine, and promotion alerts you receive.',
                      ),
                      icon: Icons.notifications_outlined,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => NotificationPreferencesScreen(
                            session: activeSession,
                          ),
                        ),
                      ),
                    )
                  else
                    _UnavailableSection(
                      title: context.tr(
                        'إعدادات التنبيهات',
                        'Notification preferences',
                      ),
                      subtitle: context.tr(
                        'سجّل الدخول لإدارة تفضيلات التنبيهات.',
                        'Sign in to manage notification preferences.',
                      ),
                      icon: Icons.notifications_outlined,
                    ),
                  const _LanguageSection(),
                  const _AppearanceSection(),
                  _GroupHeading(
                    context.tr('الرعاية الصحية', 'Health services'),
                  ),
                  _LinkSection(
                    title: context.tr(
                      'تذكيرات الأدوية',
                      'Medication reminders',
                    ),
                    subtitle: context.tr(
                      'أدر التذكيرات وسجل الجرعات.',
                      'Manage reminders and dose records.',
                    ),
                    icon: Icons.alarm_outlined,
                    route: AppRoutes.patientReminders,
                  ),
                  _LinkSection(
                    title: context.tr('التنبيهات الصحية', 'Health alerts'),
                    subtitle: context.tr(
                      'عرض تنبيهات الجرعات والمخزون.',
                      'View dose and medicine supply alerts.',
                    ),
                    icon: Icons.notifications_none_rounded,
                    route: AppRoutes.patientNotifications,
                  ),
                  _LinkSection(
                    title: context.tr(
                      'منظّم أدوية العائلة',
                      'Family medication organizer',
                    ),
                    subtitle: context.tr(
                      'مواعيد أدوية كل فرد، محفوظة على هذا الجهاز.',
                      "Each person's medicine times, saved on this device.",
                    ),
                    icon: Icons.family_restroom_rounded,
                    route: AppRoutes.patientFamilyOrganizer,
                  ),
                  _LinkSection(
                    title: context.tr('مساعد الأدوية', 'Medicine assistant'),
                    subtitle: context.tr(
                      'ابحث في معلومات نشرات الأدوية.',
                      'Search medicine information and official labels.',
                    ),
                    icon: Icons.support_agent_rounded,
                    route: AppRoutes.patientAssistant,
                  ),
                  _GroupHeading(
                    context.tr('المجتمع والمكافآت', 'Community and rewards'),
                  ),
                  _LinkSection(
                    title: context.tr('تبرعاتي', 'My donations'),
                    subtitle: context.tr(
                      'أدر عروض الأدوية المتبرع بها.',
                      'View and manage your medicine donations.',
                    ),
                    icon: Icons.volunteer_activism_outlined,
                    route: AppRoutes.patientMedicineDonation,
                  ),
                  _LinkSection(
                    title: context.tr('مكافآتي', 'My rewards'),
                    subtitle: context.tr(
                      'عرض رصيد النقاط والسجل.',
                      'View your points balance and history.',
                    ),
                    icon: Icons.redeem_outlined,
                    route: AppRoutes.patientRewards,
                  ),
                ];

                if (constraints.maxWidth < 700) {
                  return Column(
                    children: [...primarySections, ...secondarySections],
                  );
                }

                // Two columns of about the same height: the health and community
                // groups go under the orders, the rest of the account settings stay.
                final healthStart = secondarySections.indexWhere(
                  (w) =>
                      w is _GroupHeading &&
                      w.title ==
                          context.tr('الرعاية الصحية', 'Health services'),
                );
                final split = healthStart < 0
                    ? secondarySections.length
                    : healthStart;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          ...primarySections,
                          ...secondarySections.sublist(split),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        children: secondarySections.sublist(0, split),
                      ),
                    ),
                  ],
                );
              },
            ),
            _GroupHeading(context.tr('الأمان والدعم', 'Security and support')),
            if (activeSession.user != null)
              _LinkSection(
                title: context.tr('تغيير كلمة المرور', 'Change password'),
                subtitle: context.tr(
                  'حدّث كلمة المرور لحماية حسابك.',
                  'Update the password used to protect your account.',
                ),
                icon: Icons.lock_outline_rounded,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        ChangePasswordScreen(session: activeSession),
                  ),
                ),
              )
            else
              _UnavailableSection(
                title: context.tr('تغيير كلمة المرور', 'Change password'),
                subtitle: context.tr(
                  'سجّل الدخول لتغيير كلمة المرور.',
                  'Sign in to change your password.',
                ),
                icon: Icons.lock_outline_rounded,
              ),
            if (activeSession.user != null)
              _LinkSection(
                title: context.tr(
                  'الخروج من الأجهزة الأخرى',
                  'Sign out other devices',
                ),
                subtitle: context.tr(
                  'أنهِ دخولك على أي جهاز آخر، وابقَ داخلًا على هذا الجهاز.',
                  'End your sign-in on every other device and stay on this one.',
                ),
                icon: Icons.devices_outlined,
                onTap: () => _signOutEverywhere(context, activeSession),
              ),
            _LinkSection(
              title: context.tr('حذف الحساب', 'Delete account'),
              subtitle: context.tr(
                'امسح بياناتك الشخصية والصحية نهائيًا.',
                'Erase your personal and health details for good.',
              ),
              icon: Icons.person_off_outlined,
              route: AppRoutes.patientDeleteAccount,
            ),
            _LinkSection(
              title: context.tr('الخصوصية وبياناتك', 'Privacy and your data'),
              subtitle: context.tr(
                'ما الذي نحفظه، ومن يراه، وما يُرسل للمساعدات الذكية.',
                'What we keep, who sees it, and what goes to the smart assistants.',
              ),
              icon: Icons.privacy_tip_outlined,
              route: AppRoutes.privacy,
            ),
            _LinkSection(
              title: context.tr('الشكاوى والدعم', 'Help and complaints'),
              subtitle: context.tr(
                'أرسل شكوى لإدارة المنصة وتابع الرد.',
                'Send the platform a complaint and follow the reply.',
              ),
              icon: Icons.help_outline_rounded,
              route: AppRoutes.patientSupport,
            ),
            _LinkSection(
              title: context.tr('سجّل صيدليتك', 'Register your pharmacy'),
              subtitle: context.tr(
                'لأصحاب الصيدليات: قدّم طلب انضمام.',
                'For pharmacy owners: apply to join.',
              ),
              icon: Icons.add_business_outlined,
              route: AppRoutes.patientPharmacyApplication,
            ),
            const SizedBox(height: 4),
            OutlinedButton.icon(
              onPressed: activeSession.user == null || activeSession.isBusy
                  ? null
                  : () => _signOut(context, activeSession),
              icon: const Icon(Icons.logout_rounded),
              label: Text(context.tr('تسجيل الخروج', 'Sign out')),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                activeSession.user == null
                    ? context.tr(
                        'لا توجد جلسة دخول نشطة على هذا الجهاز.',
                        'There is no active session on this device.',
                      )
                    : context.tr(
                        'سيتم حذف رمز الجلسة من التخزين الآمن على هذا الجهاز.',
                        'The session token will be removed from secure storage on this device.',
                      ),
                textAlign: TextAlign.center,
                style: TextStyle(color: shifaMuted, fontSize: 12, height: 1.5),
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
      // The saved cart must not greet whoever uses this device next.
      CartStore.instance.clear();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr('تم تسجيل الخروج.', 'You have signed out.'),
            ),
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              session.errorMessage ??
                  context.tr(
                    'تعذّر إنهاء الجلسة.',
                    'Could not end the session.',
                  ),
            ),
          ),
        );
      }
    }
  }
}

Future<void> _signOutEverywhere(
  BuildContext context,
  AuthSession session,
) async {
  final ok = await confirmAction(
    context,
    title: context.tr('الخروج من الأجهزة الأخرى؟', 'Sign out other devices?'),
    message: context.tr(
      'سيُطلب تسجيل الدخول من جديد على كل جهاز آخر فتحت منه حسابك. يفيد إذا نسيت حسابك مفتوحًا أو فقدت هاتفك.',
      'Every other device that has your account open will have to sign in again. Useful if you left it open somewhere or lost a phone.',
    ),
    confirmLabel: context.tr('أخرِجها', 'Sign them out'),
  );
  if (!ok || !context.mounted) return;
  try {
    await session.signOutEverywhere();
    if (context.mounted) {
      showMessage(
        context,
        context.tr(
          'تم. حسابك مفتوح الآن على هذا الجهاز فقط.',
          'Done. Your account is now open on this device only.',
        ),
      );
    }
  } catch (error) {
    if (context.mounted) showError(context, error);
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.user,
    required this.status,
    required this.errorMessage,
    required this.onLogin,
    required this.onRegister,
    required this.onRetry,
    this.onEdit,
  });

  final VoidCallback? onEdit;
  final UserProfile? user;
  final AuthSessionStatus status;
  final String? errorMessage;
  final VoidCallback onLogin;
  final VoidCallback onRegister;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => SectionCard(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: ShifaColors.primaryContainer,
                  borderRadius: BorderRadius.circular(19),
                ),
                child: user != null && user!.name.trim().isNotEmpty
                    ? Text(
                        user!.name.trim().characters.first.toUpperCase(),
                        style: const TextStyle(
                          color: shifaGreen,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                    : const Icon(
                        Icons.person_outline_rounded,
                        color: shifaGreen,
                        size: 30,
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: user == null
                    ? Text(
                        context.tr('الملف الشخصي', 'Profile'),
                        style: TextStyle(
                          color: shifaInk,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user!.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: shifaInk,
                              fontWeight: FontWeight.w800,
                              fontSize: 19,
                            ),
                          ),
                          Text(
                            user!.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textDirection: TextDirection.ltr,
                            style: TextStyle(color: shifaMuted, fontSize: 13),
                          ),
                          const SizedBox(height: 6),
                          StatusChip(
                            label: _roleLabel(context, user!.role),
                            color: ShifaColors.primary,
                          ),
                        ],
                      ),
              ),
              if (user != null && onEdit != null)
                FilledButton.tonalIcon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(context.tr('تعديل', 'Edit')),
                ),
            ],
          ),
          if (user == null) const SizedBox(height: 16),
          if (user != null)
            const SizedBox.shrink()
          else if (status == AuthSessionStatus.restoring) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(
              context.tr(
                'جارٍ التحقق من جلسة الدخول...',
                'Checking your session...',
              ),
            ),
          ] else if (status == AuthSessionStatus.error) ...[
            Text(
              errorMessage ??
                  context.tr(
                    'تعذّر التحقق من الجلسة.',
                    'Could not verify the session.',
                  ),
              style: TextStyle(color: shifaMuted, height: 1.5),
            ),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(context.tr('إعادة المحاولة', 'Try again')),
            ),
            OutlinedButton.icon(
              onPressed: onLogin,
              icon: const Icon(Icons.login_rounded),
              label: Text(
                context.tr(
                  'تسجيل الدخول بحساب آخر',
                  'Sign in with another account',
                ),
              ),
            ),
          ] else ...[
            Text(
              context.tr(
                'لا يوجد مستخدم مسجّل الدخول.',
                'Nobody is signed in.',
              ),
              style: TextStyle(color: shifaMuted, height: 1.5),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: onLogin,
                  icon: const Icon(Icons.login_rounded),
                  label: Text(context.tr('تسجيل الدخول', 'Sign in')),
                ),
                OutlinedButton.icon(
                  onPressed: onRegister,
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  label: Text(context.tr('إنشاء حساب', 'Create account')),
                ),
              ],
            ),
          ],
        ],
      ),
    ),
  );

  static String _roleLabel(BuildContext context, String role) => switch (role) {
    'patient' => context.tr('مريض', 'Patient'),
    'pharmacy_admin' => context.tr('مدير صيدلية', 'Pharmacy manager'),
    'platform_admin' => context.tr('مدير النظام', 'System administrator'),
    _ => role,
  };
}

/// A card that opens another page.
class _LinkSection extends StatelessWidget {
  const _LinkSection({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.route,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String? route;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SectionCard(
    margin: const EdgeInsets.only(bottom: 12),
    padding: EdgeInsets.zero,
    child: ListTile(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShifaRadii.card),
      ),
      contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 8),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: ShifaColors.primaryContainer,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: shifaGreen, size: 22),
      ),
      title: Text(
        title,
        style: TextStyle(color: shifaInk, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(subtitle, style: TextStyle(color: shifaMuted)),
      trailing: Icon(
        Directionality.of(context) == TextDirection.rtl
            ? Icons.chevron_left_rounded
            : Icons.chevron_right_rounded,
        color: shifaMuted,
      ),
      onTap: onTap ?? () => Navigator.of(context).pushNamed(route!),
    ),
  );
}

class _GroupHeading extends StatelessWidget {
  const _GroupHeading(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(4, 10, 4, 8),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        title,
        style: TextStyle(
          color: shifaDeepGreen,
          fontWeight: FontWeight.w800,
          fontSize: 16,
        ),
      ),
    ),
  );
}

/// Shortcut to the dashboard of a pharmacy manager or the system administrator.
class _AdminLink extends StatelessWidget {
  const _AdminLink({required this.role});

  final String role;

  @override
  Widget build(BuildContext context) {
    final pharmacy = role == 'pharmacy_admin';
    return Card(
      color: ShifaColors.primaryContainer,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: ShifaColors.border),
      ),
      child: ListTile(
        leading: Icon(
          pharmacy
              ? Icons.local_pharmacy_outlined
              : Icons.admin_panel_settings_outlined,
          color: shifaDeepGreen,
        ),
        title: Text(
          pharmacy
              ? context.tr('لوحة مدير الصيدلية', 'Pharmacy dashboard')
              : context.tr('لوحة مدير النظام', 'Administration dashboard'),
          style: TextStyle(color: shifaDeepGreen, fontWeight: FontWeight.w800),
        ),
        trailing: Icon(Icons.chevron_right_rounded, color: shifaDeepGreen),
        onTap: () => Navigator.of(context).pushNamed(
          pharmacy
              ? AppRoutes.pharmacyAdminDashboard
              : AppRoutes.platformAdminOverview,
        ),
      ),
    );
  }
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
    color: ShifaColors.surface,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 12),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(17),
      side: BorderSide(color: ShifaColors.border),
    ),
    child: ListTile(
      contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 8),
      leading: Icon(icon, color: shifaGreen),
      title: Text(
        title,
        style: TextStyle(color: shifaInk, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(subtitle, style: TextStyle(color: shifaMuted)),
      trailing: Text(
        context.tr('غير متاح', 'Not available'),
        style: TextStyle(color: shifaMuted, fontSize: 11),
      ),
    ),
  );
}

class _LanguageSection extends StatelessWidget {
  const _LanguageSection();

  @override
  Widget build(BuildContext context) {
    final arabic = context.isArabic;
    return Card(
      color: ShifaColors.surface,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: ShifaColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.language_rounded, color: shifaGreen),
                const SizedBox(width: 10),
                Text(
                  context.tr('لغة التطبيق', 'App language'),
                  style: TextStyle(
                    color: shifaInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _LanguageChip(
                  label: 'العربية',
                  selected: arabic,
                  onTap: () => AppLocale.instance.setLanguage('ar'),
                ),
                _LanguageChip(
                  label: 'English',
                  selected: !arabic,
                  onTap: () => AppLocale.instance.setLanguage('en'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              context.tr(
                'يغيّر اللغة في الصفحة الرئيسية والقوائم والصفحات الجديدة (الطلبات والتذكيرات والمساعد ولوحات الإدارة...). بقية الصفحات ما زالت بالعربية فقط.',
                'Changes the language of the home page, the menus and the newer pages (orders, reminders, assistant, dashboards...). The other pages are still Arabic only.',
              ),
              style: TextStyle(color: shifaMuted, fontSize: 12, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// Light or dark, remembered on this device.
class _AppearanceSection extends StatelessWidget {
  const _AppearanceSection();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppTheme.instance,
    builder: (context, _) => Card(
      color: ShifaColors.surface,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: ShifaColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 6, 12, 6),
        secondary: Icon(
          AppTheme.instance.isDark
              ? Icons.dark_mode_rounded
              : Icons.light_mode_rounded,
          color: shifaGreen,
        ),
        title: Text(
          context.tr('الوضع الداكن', 'Dark mode'),
          style: TextStyle(color: shifaInk, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          context.tr(
            'ألوان أهدأ للعين في الليل. يُحفظ على هذا الجهاز.',
            'Easier on the eyes at night. Saved on this device.',
          ),
          style: TextStyle(color: shifaMuted),
        ),
        value: AppTheme.instance.isDark,
        onChanged: AppTheme.instance.setDark,
      ),
    ),
  );
}

class _LanguageChip extends StatelessWidget {
  const _LanguageChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ActionChip(
    onPressed: onTap,
    label: Text(label),
    avatar: Icon(
      selected ? Icons.check_circle_rounded : Icons.language_rounded,
      size: 17,
    ),
    backgroundColor: selected
        ? ShifaColors.primaryContainer
        : ShifaColors.surface,
    side: BorderSide(color: selected ? ShifaColors.border : ShifaColors.border),
    labelStyle: TextStyle(
      color: selected ? shifaDeepGreen : shifaMuted,
      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
    ),
  );
}
