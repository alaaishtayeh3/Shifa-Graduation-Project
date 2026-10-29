import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../services/auth_session.dart';
import '../../theme_tokens.dart';
import '../../widgets/navigation/patient_shell.dart';
import '../../widgets/sample_badge.dart';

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
        Navigator.of(context).pushReplacementNamed(AppRoutes.patientAccount);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage =
              session.errorMessage ?? 'تعذّر تسجيل الدخول. حاول مرة أخرى.';
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: 'تسجيل الدخول',
    selectedIndex: 6,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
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
                        'تسجيل الدخول إلى Shifa',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: shifaInk,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'استخدم بيانات حسابك المسجّل في خادم Shifa.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: shifaMuted),
                      ),
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.username],
                        decoration: const InputDecoration(
                          labelText: 'البريد الإلكتروني',
                          prefixIcon: Icon(Icons.email_outlined),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'أدخل البريد الإلكتروني.'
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
                          labelText: 'كلمة المرور',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            tooltip: _obscurePassword
                                ? 'إظهار كلمة المرور'
                                : 'إخفاء كلمة المرور',
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (value) => value == null || value.isEmpty
                            ? 'أدخل كلمة المرور.'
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
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.login_rounded),
                        label: Text(
                          _submitting ? 'جارٍ تسجيل الدخول...' : 'تسجيل الدخول',
                        ),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _PreviewLinks(),
          ],
        ),
      ),
    ),
  );
}

class _PreviewLinks extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xFFE9F0EC)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'معاينات الواجهات',
            style: TextStyle(color: shifaInk, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'هذه الروابط للمعاينة فقط ولا تنشئ جلسة دخول أو تغيّر صلاحيات الحساب.',
            style: TextStyle(color: shifaMuted, fontSize: 12, height: 1.5),
          ),
          const SizedBox(height: 10),
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: SampleBadge(),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () =>
                Navigator.of(context)
                    .pushReplacementNamed(AppRoutes.patientHome),
            icon: const Icon(Icons.person_outline_rounded),
            label: const Text('معاينة واجهة المريض'),
          ),
          const SizedBox(height: 6),
          FilledButton.tonalIcon(
            onPressed: () =>
                Navigator.of(context)
                    .pushNamed(AppRoutes.pharmacyAdminDashboard),
            icon: const Icon(Icons.local_pharmacy_outlined),
            label: const Text('معاينة مدير الصيدلية'),
          ),
          const SizedBox(height: 6),
          FilledButton.icon(
            onPressed: () =>
                Navigator.of(context)
                    .pushNamed(AppRoutes.platformAdminOverview),
            icon: const Icon(Icons.admin_panel_settings_outlined),
            label: const Text('معاينة مدير النظام'),
          ),
        ],
      ),
    ),
  );
}
