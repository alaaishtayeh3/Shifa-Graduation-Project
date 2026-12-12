import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/not_connected_notice.dart';

/// The two steps of resetting a password. The server cannot do it yet, so
/// nothing is sent or changed, and the screen says so.
class PasswordResetScreen extends StatefulWidget {
  const PasswordResetScreen({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _secondStep = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    if (!_secondStep) {
      setState(() => _secondStep = true);
      return;
    }
    showMessage(
      context,
      context.tr(
        'لم تتغير كلمة المرور: الخدمة غير مربوطة بعد.',
        'Your password was not changed: the service is not connected yet.',
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String? Function(String value) check, {
    bool secret = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: ShifaSpacing.sm),
    child: TextFormField(
      controller: controller,
      obscureText: secret,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      validator: (value) => check(value?.trim() ?? ''),
    ),
  );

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
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NotConnectedNotice(
                  context.tr(
                    'هذه الواجهة غير مربوطة بالخادم بعد: لن يصلك أي بريد. لإعادة تعيين كلمتك الآن تواصل مع إدارة شفاء.',
                    'This screen is not connected to the server yet: no email will arrive. To reset your password now, contact the Shifa team.',
                  ),
                ),
                if (!_secondStep)
                  _field(
                    _email,
                    context.tr('البريد الإلكتروني', 'Email'),
                    (v) => v.contains('@')
                        ? null
                        : context.tr(
                            'أدخل بريدًا صحيحًا.',
                            'Enter a valid email.',
                          ),
                  )
                else ...[
                  _field(
                    _code,
                    context.tr('رمز التحقق', 'Verification code'),
                    (v) => v.isEmpty
                        ? context.tr('أدخل الرمز.', 'Enter the code.')
                        : null,
                  ),
                  _field(
                    _password,
                    context.tr('كلمة المرور الجديدة', 'New password'),
                    (v) => v.length >= 8
                        ? null
                        : context.tr(
                            '8 أحرف على الأقل.',
                            'At least 8 characters.',
                          ),
                    secret: true,
                  ),
                  _field(
                    _confirm,
                    context.tr('تأكيد كلمة المرور', 'Confirm password'),
                    (v) => v == _password.text.trim()
                        ? null
                        : context.tr(
                            'كلمتا المرور غير متطابقتين.',
                            'The passwords do not match.',
                          ),
                    secret: true,
                  ),
                ],
                FilledButton(
                  onPressed: _submit,
                  child: Text(
                    _secondStep
                        ? context.tr('تغيير كلمة المرور', 'Change password')
                        : context.tr('التالي', 'Next'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
