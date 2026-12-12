import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/account_role.dart';
import '../../services/auth_session.dart';
import '../../theme_tokens.dart';
import '../../widgets/auth_brand.dart';
import '../../widgets/common_widgets.dart';

/// The first page of the app: sign in, create an account, or look around as a guest.
/// Someone whose saved session is still valid skips it.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, this.session});

  final AuthSession? session;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _leaving = false;

  AuthSession get _session => widget.session ?? AuthSession.instance;

  void _go(String route) {
    if (_leaving) return;
    _leaving = true;
    Navigator.of(context).pushReplacementNamed(route);
  }

  // Patients land on the home page; staff on their own dashboard.
  String? _routeFor(String? role) => AccountRole.fromId(role)?.dashboardRoute;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _session,
    builder: (context, _) {
      if (_session.isAuthenticated) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _leaving) return;
          final destination = _routeFor(_session.user?.role);
          if (destination == null) {
            _session.signOut();
          } else {
            _go(destination);
          }
        });
      }
      final checking =
          _session.isAuthenticated ||
          _session.status == AuthSessionStatus.restoring;

      return Scaffold(
        backgroundColor: ShifaColors.background,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= ShifaBreakpoints.wide;
            final panel = _Options(
              checking: checking,
              showBrand: !wide,
              onGo: _go,
            );
            if (!wide) return SafeArea(child: panel);
            return Row(
              children: [
                const Expanded(
                  flex: 5,
                  child: AuthBrandPanel(showBackgroundImage: true),
                ),
                Expanded(flex: 4, child: SafeArea(child: panel)),
              ],
            );
          },
        ),
      );
    },
  );
}

class _Options extends StatelessWidget {
  const _Options({
    required this.checking,
    required this.showBrand,
    required this.onGo,
  });

  final bool checking;
  final bool showBrand;
  final ValueChanged<String> onGo;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 0),
        child: Row(
          children: [
            const Spacer(),
            // showBrand is only true on narrow screens, where the icon-only toggle fits.
            const ThemeToggle(),
            LanguageToggle(compact: showBrand),
          ],
        ),
      ),
      Expanded(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.fromSTEB(24, 20, 24, 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: checking
                  ? const Center(child: CircularProgressIndicator())
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (showBrand) ...[
                          const Center(
                            child: AuthBrandMark(
                              onDark: false,
                              transparentLogo: true,
                            ),
                          ),
                          const SizedBox(height: 28),
                        ],
                        Text(
                          context.tr('مرحبًا بك في شفاء', 'Welcome to Shifa'),
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(
                                color: shifaInk,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          context.tr(
                            'سجّل الدخول أو أنشئ حسابًا، أو تصفّح كزائر.',
                            'Sign in or create an account, or just look around as a guest.',
                          ),
                          style: TextStyle(color: shifaMuted, height: 1.5),
                        ),
                        const SizedBox(height: 28),
                        FilledButton.icon(
                          onPressed: () => onGo(AppRoutes.login),
                          icon: const Icon(Icons.login_rounded),
                          label: Text(context.tr('تسجيل الدخول', 'Sign in')),
                          style: _buttonShape(),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => onGo(AppRoutes.register),
                          icon: const Icon(Icons.person_add_alt_1_rounded),
                          label: Text(
                            context.tr('إنشاء حساب', 'Create account'),
                          ),
                          style: _buttonShape(outlined: true),
                        ),
                        const SizedBox(height: 12),
                        TextButton.icon(
                          onPressed: () => onGo(AppRoutes.patientHome),
                          icon: const Icon(Icons.explore_outlined),
                          label: Text(
                            context.tr('المتابعة كزائر', 'Continue as guest'),
                          ),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          context.tr(
                            'يمكنك البحث عن الأدوية ومقارنة الأسعار بدون حساب. سجّل الدخول لاحقًا لإتمام الطلبات وحفظ بياناتك.',
                            'You can search medicines and compare prices without an account. Sign in later to place orders and keep your details.',
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: shifaMuted,
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextButton.icon(
                          onPressed: () => onGo(AppRoutes.staffLogin),
                          icon: const Icon(
                            Icons.admin_panel_settings_outlined,
                            size: 18,
                          ),
                          label: Text(
                            context.tr(
                              'دخول الإدارة والصيدليات',
                              'Staff and pharmacy sign in',
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    ],
  );

  ButtonStyle _buttonShape({bool outlined = false}) =>
      (outlined
              ? OutlinedButton.styleFrom(
                  side: BorderSide(color: ShifaColors.border),
                  backgroundColor: ShifaColors.surface,
                )
              : FilledButton.styleFrom())
          .copyWith(
            minimumSize: const WidgetStatePropertyAll(
              Size.fromHeight(ShifaSizes.touchTarget),
            ),
            padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(vertical: 14),
            ),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(ShifaRadii.control),
              ),
            ),
          );
}
