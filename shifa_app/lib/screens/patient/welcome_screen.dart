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
                          style: const TextStyle(
                            color: shifaMuted,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 28),
                        for (final role in AccountRole.all) ...[
                          _RoleOption(
                            role: role,
                            onTap: () => Navigator.of(context)
                                .pushReplacementNamed(
                                  AppRoutes.login,
                                  arguments: role.id,
                                ),
                          ),
                          const SizedBox(height: 12),
                        ],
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
                          style: const TextStyle(
                            color: shifaMuted,
                            fontSize: 13,
                            height: 1.5,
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
                  side: const BorderSide(color: Color(0xFFDCE7E1)),
                  backgroundColor: Colors.white,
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

class _RoleOption extends StatelessWidget {
  const _RoleOption({required this.role, required this.onTap});

  final AccountRole role;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    margin: EdgeInsets.zero,
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ShifaRadii.card),
      side: const BorderSide(color: Color(0xFFDCE7E1)),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(ShifaRadii.card),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: ShifaColors.primary.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(14),
              ),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(role.icon, color: ShifaColors.primary),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(role.arabicTitle, role.englishTitle),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: shifaInk,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    role.englishTitle,
                    style: const TextStyle(
                      color: ShifaColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    role.englishDescription,
                    style: const TextStyle(
                      color: shifaMuted,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, color: shifaMuted),
          ],
        ),
      ),
    ),
  );
}
