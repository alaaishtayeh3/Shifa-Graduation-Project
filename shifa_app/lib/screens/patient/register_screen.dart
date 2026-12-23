import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../services/auth_session.dart';
import '../../theme_tokens.dart';
import '../../widgets/auth_brand.dart';
import '../../widgets/common_widgets.dart';

/// Creates a patient account and signs in with it. Laid out like the sign-in page.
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
      if (mounted) {
        Navigator.of(context).pushReplacementNamed(AppRoutes.patientAccount);
      }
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

  void _back() => Navigator.of(context).canPop()
      ? Navigator.of(context).pop()
      : Navigator.of(context).pushReplacementNamed(AppRoutes.welcome);

  // The sign-in page may already be right behind this one: go back to it
  // instead of stacking a second copy.
  void _toSignIn() {
    final cameFromSignIn =
        ModalRoute.of(context)?.settings.arguments == AppRoutes.login;
    if (cameFromSignIn && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacementNamed(AppRoutes.login);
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
          borderSide: BorderSide(color: ShifaColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ShifaRadii.control),
          borderSide: BorderSide(color: ShifaColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ShifaRadii.control),
          borderSide: const BorderSide(color: ShifaColors.primary, width: 1.5),
        ),
        suffixIcon: suffix,
      );

  Widget _form({required bool showBrand}) => Column(
    children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 0),
        child: Row(
          children: [
            Flexible(
              child: TextButton.icon(
                onPressed: _back,
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: Text(
                  context.tr('رجوع', 'Back'),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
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
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (showBrand) ...[
                      const Center(child: AuthBrandMark(onDark: false)),
                      const SizedBox(height: 28),
                    ],
                    Text(
                      context.tr(
                        'أنشئ حسابك في شفاء',
                        'Create your Shifa account',
                      ),
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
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
                      style: TextStyle(color: shifaMuted, height: 1.5),
                    ),
                    const SizedBox(height: 28),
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
                          tooltip: _obscure
                              ? context.tr('إظهار كلمة المرور', 'Show password')
                              : context.tr('إخفاء كلمة المرور', 'Hide password'),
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
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: ShifaColors.errorContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              size: 20,
                              color: ShifaColors.error,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _error!,
                                style: TextStyle(color: ShifaColors.error),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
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
                          borderRadius: BorderRadius.circular(
                            ShifaRadii.control,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          context.tr('لديك حساب؟', 'Already have an account?'),
                          style: TextStyle(color: shifaMuted),
                        ),
                        TextButton(
                          onPressed: _submitting ? null : _toSignIn,
                          child: Text(context.tr('سجّل الدخول', 'Sign in')),
                        ),
                      ],
                    ),
                    Center(
                      child: TextButton.icon(
                        onPressed: () =>
                            Navigator.of(context).pushNamed(AppRoutes.privacy),
                        icon: const Icon(Icons.privacy_tip_outlined, size: 16),
                        label: Text(
                          context.tr(
                            'كيف نتعامل مع بياناتك',
                            'How we handle your data',
                          ),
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
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShifaColors.background,
    body: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= ShifaBreakpoints.wide;
        if (!wide) return SafeArea(child: _form(showBrand: true));
        return Row(
          children: [
            const Expanded(flex: 5, child: AuthBrandPanel()),
            Expanded(flex: 4, child: SafeArea(child: _form(showBrand: false))),
          ],
        );
      },
    ),
  );
}
