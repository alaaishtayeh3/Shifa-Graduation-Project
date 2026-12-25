import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../services/api_http.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';

/// "I forgot my password". Shifa has no email service, so the request goes to the
/// platform administrators, who set a temporary password and hand it over.
class PasswordResetScreen extends StatefulWidget {
  const PasswordResetScreen({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  final _contact = TextEditingController();
  bool _sending = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _contact.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ApiHttp.send(
        'POST',
        '/auth/password-reset-requests',
        auth: false,
        body: {
          'email': _email.text.trim(),
          if (_contact.text.trim().isNotEmpty) 'contact': _contact.text.trim(),
        },
      );
      if (mounted) setState(() => _sent = true);
    } catch (error) {
      if (mounted) setState(() => _error = errorText(context, error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShifaColors.background,
    appBar: AppBar(
      title: Text(context.tr('استعادة كلمة المرور', 'Reset password')),
    ),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(ShifaSpacing.md),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: _sent ? _done(context) : _request(context),
        ),
      ),
    ),
  );

  Widget _request(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: ShifaColors.primaryContainer,
          child: Icon(Icons.lock_reset_rounded, color: shifaGreen, size: 30),
        ),
        const SizedBox(height: 14),
        Text(
          context.tr('نسيت كلمة المرور؟', 'Forgot your password?'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: shifaInk,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          context.tr(
            'أرسل طلبًا إلى فريق شفاء. سيتواصل معك أحد المشرفين ويعطيك كلمة مرور مؤقتة، تغيّرها بعد الدخول.',
            'Send a request to the Shifa team. An administrator will contact you with a temporary password, which you change after signing in.',
          ),
          textAlign: TextAlign.center,
          style: TextStyle(color: shifaMuted, height: 1.6),
        ),
        const SizedBox(height: ShifaSpacing.md),
        TextFormField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(
            labelText: context.tr('البريد الإلكتروني للحساب', 'Account email'),
            prefixIcon: const Icon(Icons.alternate_email_rounded),
          ),
          validator: (value) =>
              RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value?.trim() ?? '')
              ? null
              : context.tr('أدخل بريدًا صحيحًا.', 'Enter a valid email.'),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        TextFormField(
          controller: _contact,
          keyboardType: TextInputType.phone,
          maxLength: 120,
          decoration: InputDecoration(
            labelText: context.tr(
              'رقم هاتف للتواصل (اختياري)',
              'Phone number to reach you (optional)',
            ),
            prefixIcon: const Icon(Icons.phone_outlined),
            counterText: '',
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: TextStyle(
              color: ShifaColors.error,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        const SizedBox(height: ShifaSpacing.md),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          onPressed: _sending ? null : _submit,
          icon: _sending
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.send_rounded),
          label: Text(context.tr('أرسل الطلب', 'Send the request')),
        ),
      ],
    ),
  );

  Widget _done(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CircleAvatar(
        radius: 30,
        backgroundColor: ShifaColors.successContainer,
        child: Icon(
          Icons.mark_email_read_outlined,
          color: ShifaColors.success,
          size: 30,
        ),
      ),
      const SizedBox(height: 14),
      Text(
        context.tr('وصلنا طلبك', 'Request received'),
        textAlign: TextAlign.center,
        style: TextStyle(
          color: shifaInk,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        context.tr(
          'إن كان هذا البريد مسجلًا في شفاء، سيتواصل معك أحد المشرفين قريبًا بكلمة مرور مؤقتة. لا تشارك كلمة المرور مع أي شخص آخر.',
          'If this email is registered with Shifa, an administrator will contact you soon with a temporary password. Do not share it with anyone else.',
        ),
        textAlign: TextAlign.center,
        style: TextStyle(color: shifaMuted, height: 1.6),
      ),
      const SizedBox(height: ShifaSpacing.md),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: () => Navigator.of(context).maybePop(),
        child: Text(context.tr('العودة لتسجيل الدخول', 'Back to sign in')),
      ),
    ],
  );
}
