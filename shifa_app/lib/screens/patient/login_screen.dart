import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/account_role.dart';
import '../../models/social_providers.dart';
import '../../services/api_client.dart' show ApiException;
import '../../services/auth_session.dart';
import '../../services/social_sign_in.dart';
import '../../theme_tokens.dart';
import '../../widgets/auth_brand.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/google_web_button.dart';

/// Where to go after signing in: admins land on their own dashboard.
String? homeRouteForRole(String? role) =>
    AccountRole.fromId(role)?.dashboardRoute;

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.session,
    this.selectedRole = 'patient',
    this.socialSignIn = const PluginSocialSignIn(),
  });

  final AuthSession? session;
  final String selectedRole;

  /// Opens the Google and Facebook sign-in on the device. Tests pass a fake.
  final SocialSignIn socialSignIn;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _rememberMe = true;
  bool _submitting = false;
  String? _errorMessage;
  SocialProviders _providers = SocialProviders.none;

  AuthSession get _session => widget.session ?? AuthSession.instance;

  @override
  void initState() {
    super.initState();
    _session.loadSocialProviders().then((providers) {
      if (mounted) setState(() => _providers = providers);
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Runs one sign-in attempt. [attempt] returns false when the user backed out (nothing to do).
  /// [provider] is "Google" or "Facebook" for a social sign-in, so its errors get their own wording.
  Future<void> _run(Future<bool> Function() attempt, {String? provider}) async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    final session = _session;
    try {
      if (await attempt() && mounted) {
        final actualRole = session.user?.role;
        if (actualRole != widget.selectedRole) {
          await session.signOut();
          if (mounted) {
            setState(
              () => _errorMessage = context.tr(
                'نوع الحساب لا يطابق خيار تسجيل الدخول. اختر نوع الحساب الصحيح وحاول مرة أخرى.',
                'This account does not match the selected login type. Choose the correct account type and try again.',
              ),
            );
          }
          return;
        }
        final destination = homeRouteForRole(actualRole);
        if (destination == null) {
          await session.signOut();
          if (mounted) {
            setState(
              () => _errorMessage = context.tr(
                'نوع الحساب غير معروف. يرجى التواصل مع الدعم.',
                'This account type is not recognized. Please contact support.',
              ),
            );
          }
          return;
        }
        Navigator.of(context).pushReplacementNamed(destination);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = provider != null
              ? _socialError(error, provider)
              : session.errorMessage ??
                    context.tr(
                      'تعذّر تسجيل الدخول. حاول مرة أخرى.',
                      'Could not sign in. Please try again.',
                    );
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true) return;
    await _run(() async {
      await _session.signIn(
        email: _emailController.text,
        password: _passwordController.text,
        rememberMe: _rememberMe,
      );
      return true;
    });
  }

  // Google on the web: Google's own button hands over the ID token.
  Future<void> _googleToken(String idToken) => _run(() async {
    await _session.signInWithGoogle(idToken, rememberMe: _rememberMe);
    return true;
  }, provider: 'Google');

  Future<void> _google() => _run(() async {
    final idToken = await widget.socialSignIn.googleIdToken(
      _providers.googleClientId!,
    );
    if (idToken == null) return false;
    await _session.signInWithGoogle(idToken, rememberMe: _rememberMe);
    return true;
  }, provider: 'Google');

  Future<void> _facebook() => _run(() async {
    final accessToken = await widget.socialSignIn.facebookAccessToken(
      _providers.facebookAppId!,
    );
    if (accessToken == null) return false;
    await _session.signInWithFacebook(accessToken, rememberMe: _rememberMe);
    return true;
  }, provider: 'Facebook');

  // Shown while the server has no credentials for that provider (see backend/.env.example).
  void _showNotSetUp(String provider) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.tr(
            'تسجيل الدخول عبر $provider لم يُفعَّل بعد على الخادم. استخدم البريد الإلكتروني وكلمة المرور.',
            'Signing in with $provider is not set up on this server yet. Please use your email and password.',
          ),
        ),
      ),
    );
  }

  void _googleError(Object error) {
    if (mounted) setState(() => _errorMessage = _socialError(error, 'Google'));
  }

  String _socialError(Object error, String provider) {
    if (error is ApiException) {
      switch (error.statusCode) {
        case 400:
          return context.tr(
            'لم يشارك حساب $provider بريدًا إلكترونيًا. اسمح بمشاركة البريد أو استخدم طريقة أخرى.',
            'Your $provider account did not share an email address. Allow email access or use another way to sign in.',
          );
        case 403:
          return context.tr(
            'هذا البريد يخص حساب موظف. سجّل الدخول بكلمة المرور.',
            'This email belongs to a staff account. Please sign in with your password.',
          );
        case 501:
          return context.tr(
            'تسجيل الدخول عبر $provider غير مفعّل على الخادم.',
            'Signing in with $provider is not turned on for this server.',
          );
      }
      if (error.statusCode == null || error.statusCode! >= 500) {
        return context.tr(
          'تعذّر الاتصال بالخادم. حاول مرة أخرى.',
          'Could not reach the server. Please try again.',
        );
      }
    }
    return context.tr(
      'تعذّر تسجيل الدخول عبر $provider. حاول مرة أخرى.',
      'Could not sign in with $provider. Please try again.',
    );
  }

  // The server has no password-reset endpoint yet, so this points people to the support route.
  void _showForgotPassword() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('نسيت كلمة المرور؟', 'Forgot your password?')),
        content: Text(
          context.tr(
            'استعادة كلمة المرور عبر البريد غير متاحة بعد. تواصل مع إدارة منصة شفاء لإعادة تعيين كلمة مرورك.',
            'Password reset by email is not available yet. Contact the Shifa team to have your password reset.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(context.tr('حسنًا', 'OK')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShifaColors.background,
    body: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= ShifaBreakpoints.wide;
        final form = _FormPanel(
          showBrand: !wide,
          role: AccountRole.fromId(widget.selectedRole) ?? AccountRole.patient,
          formKey: _formKey,
          emailController: _emailController,
          passwordController: _passwordController,
          obscurePassword: _obscurePassword,
          rememberMe: _rememberMe,
          submitting: _submitting,
          errorMessage: _errorMessage,
          onToggleObscure: () =>
              setState(() => _obscurePassword = !_obscurePassword),
          onRememberChanged: (value) => setState(() => _rememberMe = value),
          onForgotPassword: _showForgotPassword,
          providers: _providers,
          onGoogle: _google,
          onGoogleToken: _googleToken,
          onGoogleError: _googleError,
          onFacebook: _facebook,
          onNotSetUp: _showNotSetUp,
          onSubmit: _submit,
        );
        if (!wide) return SafeArea(child: form);
        return Row(
          children: [
            const Expanded(flex: 5, child: AuthBrandPanel()),
            Expanded(flex: 4, child: SafeArea(child: form)),
          ],
        );
      },
    ),
  );
}

class _FormPanel extends StatelessWidget {
  const _FormPanel({
    required this.showBrand,
    required this.role,
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.obscurePassword,
    required this.rememberMe,
    required this.submitting,
    required this.errorMessage,
    required this.onToggleObscure,
    required this.onRememberChanged,
    required this.onForgotPassword,
    required this.providers,
    required this.onGoogle,
    required this.onGoogleToken,
    required this.onGoogleError,
    required this.onFacebook,
    required this.onNotSetUp,
    required this.onSubmit,
  });

  final bool showBrand;
  final AccountRole role;
  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool obscurePassword;
  final bool rememberMe;
  final bool submitting;
  final String? errorMessage;
  final VoidCallback onToggleObscure;
  final ValueChanged<bool> onRememberChanged;
  final VoidCallback onForgotPassword;
  final SocialProviders providers;
  final VoidCallback onGoogle;
  final ValueChanged<String> onGoogleToken;
  final ValueChanged<Object> onGoogleError;
  final VoidCallback onFacebook;
  final ValueChanged<String> onNotSetUp;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 0),
        child: Row(
          children: [
            Flexible(
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).canPop()
                    ? Navigator.of(context).pop()
                    : Navigator.of(context)
                          .pushReplacementNamed(AppRoutes.welcome),
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: Text(
                  context.tr('رجوع', 'Back'),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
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
              child: Form(
                key: formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (showBrand) ...[
                      const Center(child: AuthBrandMark(onDark: false)),
                      const SizedBox(height: 28),
                    ],
                    Text(
                      context.tr(role.arabicTitle, role.englishTitle),
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            color: shifaInk,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr(
                        'سجّل الدخول للوصول إلى طلباتك وتذكيرات أدويتك.',
                        'Sign in to see your orders and medication reminders.',
                      ),
                      style: const TextStyle(color: shifaMuted, height: 1.5),
                    ),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.username],
                      decoration: _fieldDecoration(
                        label: context.tr('البريد الإلكتروني', 'Email'),
                        icon: Icons.email_outlined,
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? context.tr(
                              'أدخل البريد الإلكتروني.',
                              'Enter your email.',
                            )
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: passwordController,
                      obscureText: obscurePassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onFieldSubmitted: (_) => onSubmit(),
                      decoration: _fieldDecoration(
                        label: context.tr('كلمة المرور', 'Password'),
                        icon: Icons.lock_outline_rounded,
                        suffix: IconButton(
                          tooltip: obscurePassword
                              ? context.tr('إظهار كلمة المرور', 'Show password')
                              : context.tr(
                                  'إخفاء كلمة المرور',
                                  'Hide password',
                                ),
                          onPressed: onToggleObscure,
                          icon: Icon(
                            obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (value) => value == null || value.isEmpty
                          ? context.tr(
                              'أدخل كلمة المرور.',
                              'Enter your password.',
                            )
                          : null,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: submitting
                              ? null
                              : () => onRememberChanged(!rememberMe),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Checkbox(
                                value: rememberMe,
                                onChanged: submitting
                                    ? null
                                    : (v) => onRememberChanged(v ?? false),
                              ),
                              Text(context.tr('تذكّرني', 'Remember me')),
                              const SizedBox(width: 8),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: submitting ? null : onForgotPassword,
                          child: Text(
                            context.tr('نسيت كلمة المرور؟', 'Forgot password?'),
                          ),
                        ),
                      ],
                    ),
                    if (errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFDECEA),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 20,
                              color: Color(0xFFB3261E),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                errorMessage!,
                                style: const TextStyle(
                                  color: Color(0xFFB3261E),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: submitting ? null : onSubmit,
                      icon: submitting
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.login_rounded),
                      label: Text(
                        submitting
                            ? context.tr(
                                'جارٍ تسجيل الدخول...',
                                'Signing in...',
                              )
                            : context.tr('تسجيل الدخول', 'Sign in'),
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
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        const Expanded(
                          child: Divider(color: Color(0xFFDCE7E1)),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            context.tr('أو تابع عبر', 'Or continue with'),
                            style: const TextStyle(
                              color: shifaMuted,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const Expanded(
                          child: Divider(color: Color(0xFFDCE7E1)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _socialButtons(),
                    const SizedBox(height: 14),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          context.tr(
                            'ليس لديك حساب؟',
                            "Don't have an account?",
                          ),
                          style: const TextStyle(color: shifaMuted),
                        ),
                        TextButton(
                          onPressed: submitting
                              ? null
                              : () => Navigator.of(context)
                                    .pushReplacementNamed(AppRoutes.register),
                          child: Text(context.tr('أنشئ حسابًا', 'Create one')),
                        ),
                      ],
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

  // Both buttons are always shown. One the server has not set up yet explains that when tapped.
  Widget _socialButtons() {
    // Google's web button is drawn by Google and is wide, so on the web the buttons stack.
    final Widget google = providers.google && kIsWeb
        ? Center(
            child: GoogleWebButton(
              clientId: providers.googleClientId!,
              onIdToken: onGoogleToken,
              onError: onGoogleError,
            ),
          )
        : _SocialButton(
            label: 'Google',
            mark: 'G',
            markColor: const Color(0xFFDB4437),
            onPressed: submitting
                ? null
                : providers.google
                ? onGoogle
                : () => onNotSetUp('Google'),
          );
    final facebook = _SocialButton(
      label: 'Facebook',
      mark: 'f',
      markColor: const Color(0xFF1877F2),
      onPressed: submitting
          ? null
          : providers.facebook
          ? onFacebook
          : () => onNotSetUp('Facebook'),
    );

    if (kIsWeb) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [google, const SizedBox(height: 12), facebook],
      );
    }
    return Row(
      children: [
        Expanded(child: google),
        const SizedBox(width: 12),
        Expanded(child: facebook),
      ],
    );
  }

  InputDecoration _fieldDecoration({
    required String label,
    required IconData icon,
    Widget? suffix,
  }) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon),
    suffixIcon: suffix,
    filled: true,
    fillColor: Colors.white,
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
  );
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.label,
    required this.mark,
    required this.markColor,
    required this.onPressed,
  });

  final String label;
  final String mark;
  final Color markColor;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      foregroundColor: shifaInk,
      backgroundColor: Colors.white,
      side: const BorderSide(color: Color(0xFFDCE7E1)),
      padding: const EdgeInsets.symmetric(vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Material has no brand icons, so the providers are shown with a coloured letter.
        Text(
          mark,
          style: TextStyle(
            color: markColor,
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
      ],
    ),
  );
}
