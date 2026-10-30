import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../services/auth_session.dart';
import '../../theme_tokens.dart';
import '../../widgets/navigation/patient_shell.dart';

/// Where to go after signing in: admins land on their own dashboard.
String homeRouteForRole(String? role) => switch (role) {
  'pharmacy_admin' => AppRoutes.pharmacyAdminDashboard,
  'platform_admin' => AppRoutes.platformAdminOverview,
  _ => AppRoutes.patientAccount,
};

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.session});

  final AuthSession? session;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true || _submitting) return;
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    final session = widget.session ?? AuthSession.instance;
    try {
      await session.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
      if (mounted) {
        Navigator.of(context).pushReplacementNamed(homeRouteForRole(session.user?.role));
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage =
              session.errorMessage ??
              context.tr('تعذّر تسجيل الدخول. حاول مرة أخرى.', 'Could not sign in. Please try again.');
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('تسجيل الدخول', 'Sign in'),
    selectedIndex: 6,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Card(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: Color(0xFFE9F0EC)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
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
                    context.tr('تسجيل الدخول إلى Shifa', 'Sign in to Shifa'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: shifaInk,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.tr(
                      'استخدم بيانات حسابك المسجّل في خادم Shifa.',
                      'Use your Shifa account details.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: shifaMuted),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.username],
                    decoration: InputDecoration(
                      labelText: context.tr('البريد الإلكتروني', 'Email'),
                      prefixIcon: const Icon(Icons.email_outlined),
                      border: const OutlineInputBorder(),
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? context.tr('أدخل البريد الإلكتروني.', 'Enter your email.')
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    onFieldSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: context.tr('كلمة المرور', 'Password'),
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword
                            ? context.tr('إظهار كلمة المرور', 'Show password')
                            : context.tr('إخفاء كلمة المرور', 'Hide password'),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (value) => value == null || value.isEmpty
                        ? context.tr('أدخل كلمة المرور.', 'Enter your password.')
                        : null,
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFFB3261E)),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _submitting ? null : _submit,
                    icon: _submitting
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.login_rounded),
                    label: Text(
                      _submitting
                          ? context.tr('جارٍ تسجيل الدخول...', 'Signing in...')
                          : context.tr('تسجيل الدخول', 'Sign in'),
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _submitting
                        ? null
                        : () => Navigator.of(context).pushReplacementNamed(AppRoutes.register),
                    child: Text(
                      context.tr('ليس لديك حساب؟ أنشئ حسابًا', "Don't have an account? Create one"),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
