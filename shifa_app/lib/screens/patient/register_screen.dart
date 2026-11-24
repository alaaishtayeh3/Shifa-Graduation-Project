import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../services/auth_session.dart';
import '../../theme_tokens.dart';
import '../../widgets/navigation/patient_shell.dart';

/// Creates a patient account and signs in with it.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, this.session});

  final AuthSession? session;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final session = widget.session ?? AuthSession.instance;
    try {
      await session.register(
        name: _name.text,
        email: _email.text,
        password: _password.text,
      );
      if (mounted)
        Navigator.of(context).pushReplacementNamed(AppRoutes.patientAccount);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error =
              session.errorMessage ??
              context.tr(
                'تعذّر إنشاء الحساب. حاول مرة أخرى.',
                'Could not create the account. Please try again.',
              );
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  InputDecoration _decoration(String label, IconData icon, {Widget? suffix}) =>
      InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: ShifaColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ShifaRadii.control),
          borderSide: const BorderSide(color: ShifaColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ShifaRadii.control),
          borderSide: const BorderSide(color: ShifaColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ShifaRadii.control),
          borderSide: const BorderSide(color: ShifaColors.primary, width: 1.5),
        ),
        suffixIcon: suffix,
      );

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('إنشاء حساب', 'Create account'),
    selectedIndex: 6,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Card(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ShifaRadii.panel),
            side: const BorderSide(color: ShifaColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(ShifaSpacing.xl),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.tr('إنشاء حساب مريض', 'Create a patient account'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: shifaInk,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.tr(
                      'تحتاج إلى حساب لتقديم الطلبات وتتبعها وإضافة تذكيرات الأدوية.',
                      'You need an account to place and track orders and to set medication reminders.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: shifaMuted, height: 1.5),
                  ),
                  const SizedBox(height: 22),
                  TextFormField(
                    controller: _name,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.name],
                    decoration: _decoration(
                      context.tr('الاسم', 'Name'),
                      Icons.badge_outlined,
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? context.tr('أدخل اسمك.', 'Enter your name.')
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    decoration: _decoration(
                      context.tr('البريد الإلكتروني', 'Email'),
                      Icons.email_outlined,
                    ),
                    validator: (v) {
                      final value = v?.trim() ?? '';
                      if (!value.contains('@') || !value.contains('.')) {
                        return context.tr(
                          'أدخل بريدًا إلكترونيًا صحيحًا.',
                          'Enter a valid email.',
                        );
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _password,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: _decoration(
                      context.tr(
                        'كلمة المرور (8 أحرف على الأقل)',
                        'Password (at least 8 characters)',
                      ),
                      Icons.lock_outline_rounded,
                      suffix: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (v) => (v ?? '').length < 8
                        ? context.tr(
                            'كلمة المرور قصيرة (8 أحرف على الأقل).',
                            'Password is too short (8 characters minimum).',
                          )
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _confirm,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: _decoration(
                      context.tr('تأكيد كلمة المرور', 'Confirm password'),
                      Icons.lock_outline_rounded,
                    ),
                    validator: (v) => v != _password.text
                        ? context.tr(
                            'كلمتا المرور غير متطابقتين.',
                            'The passwords do not match.',
                          )
                        : null,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      _error!,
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
                        : const Icon(Icons.person_add_alt_1_rounded),
                    label: Text(
                      _submitting
                          ? context.tr(
                              'جارٍ إنشاء الحساب...',
                              'Creating account...',
                            )
                          : context.tr('إنشاء حساب', 'Create account'),
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(
                        ShifaSizes.touchTarget,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(ShifaRadii.control),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _submitting
                        ? null
                        : () =>
                              Navigator.of(context)
                                  .pushReplacementNamed(AppRoutes.login),
                    child: Text(
                      context.tr(
                        'لديك حساب؟ سجّل الدخول',
                        'Already have an account? Sign in',
                      ),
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
