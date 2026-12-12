import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/platform_labels.dart';
import '../../models/platform_models.dart';
import '../../services/admin_api.dart';
import '../../services/app_theme.dart';
import '../../services/auth_session.dart';
import '../../services/platform_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin/admin_shell.dart';
import '../../widgets/admin/admin_ui.dart';
import '../../widgets/async_states.dart';
import '../../widgets/common_widgets.dart';
import '../patient/change_password_screen.dart';
import '../patient/personal_information_screen.dart';

class AdminSettingsPage extends StatelessWidget {
  const AdminSettingsPage({super.key});

  void _push(BuildContext context, Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final user = AuthSession.instance.user;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminPageHeader(title: context.tr('الإعدادات', 'Settings')),
        AdminColumns(
          children: [
            AdminPanel(
              title: context.tr('حسابك', 'Your account'),
              child: Column(
                children: [
                  if (user != null)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: InitialsAvatar(user.name),
                      title: Text(user.name),
                      subtitle: Text(user.email),
                    ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.badge_outlined),
                    title: Text(
                      context.tr('المعلومات الشخصية', 'Personal information'),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _push(
                      context,
                      PersonalInformationScreen(session: AuthSession.instance),
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.lock_outline_rounded),
                    title: Text(
                      context.tr('تغيير كلمة المرور', 'Change password'),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _push(
                      context,
                      ChangePasswordScreen(session: AuthSession.instance),
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.language_rounded),
                    title: Text(context.tr('اللغة', 'Language')),
                    trailing: const LanguageToggle(),
                  ),
                  ListenableBuilder(
                    listenable: AppTheme.instance,
                    builder: (context, _) => SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(Icons.dark_mode_outlined),
                      title: Text(context.tr('الوضع الداكن', 'Dark mode')),
                      value: AppTheme.instance.isDark,
                      onChanged: AppTheme.instance.setDark,
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.logout_rounded,
                      color: ShifaColors.error,
                    ),
                    title: Text(context.tr('تسجيل الخروج', 'Sign out')),
                    onTap: () => signOutAndLeave(context),
                  ),
                ],
              ),
            ),
            const _PlatformRules(),
          ],
        ),
      ],
    );
  }
}

/// Platform-wide rules. Each switch is saved as soon as it is changed.
class _PlatformRules extends StatefulWidget {
  const _PlatformRules();

  @override
  State<_PlatformRules> createState() => _PlatformRulesState();
}

class _PlatformRulesState extends State<_PlatformRules> {
  PlatformRules? _rules;
  Object? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final rules = await PlatformApi.rules();
      if (mounted) setState(() => _rules = rules);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _set(String name, bool value) async {
    setState(() => _saving = true);
    try {
      final rules = await PlatformAdminApi.setRule(name, value);
      if (mounted) setState(() => _rules = rules);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _rule(String name, bool value, String hint) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(ruleLabel(context, name)),
    subtitle: Text(hint),
    value: value,
    onChanged: _saving ? null : (value) => _set(name, value),
  );

  @override
  Widget build(BuildContext context) => AdminPanel(
    title: context.tr('إعدادات المنصة', 'Platform rules'),
    child: switch ((_rules, _error)) {
      (final rules?, _) => Column(
        children: [
          _rule(
            'acceptApplications',
            rules.acceptApplications,
            context.tr(
              'كل طلب يمر على مراجعتك.',
              'You review every application.',
            ),
          ),
          _rule(
            'deliveryEnabled',
            rules.deliveryEnabled,
            context.tr(
              'إيقافه يمنع طلبات التوصيل الجديدة.',
              'Off stops new delivery orders.',
            ),
          ),
          _rule(
            'donationsOpen',
            rules.donationsOpen,
            context.tr('يمكن إيقافها مؤقتًا.', 'Can be paused.'),
          ),
          _rule(
            'maintenanceMode',
            rules.maintenanceMode,
            context.tr('يمنع الطلبات الجديدة.', 'Stops new orders.'),
          ),
        ],
      ),
      (_, final error?) => ErrorBlock(
        message: errorText(context, error),
        onRetry: _load,
      ),
      _ => const LoadingBlock(),
    },
  );
}
