import 'dart:convert';

import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../services/api_client.dart';
import '../../services/auth_session.dart';
import '../../theme_tokens.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, required this.session});

  final AuthSession session;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  static const _minimumLength = 8;
  static const _maximumBytes = 72;

  final _formKey = GlobalKey<FormState>();
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _currentPassword.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  String? _required(String? value) => value == null || value.isEmpty
      ? context.tr('أدخل كلمة المرور.', 'Enter your password.')
      : null;

  String? _validateNewPassword(String? value) {
    final empty = _required(value);
    if (empty != null) return empty;
    if (value!.length < _minimumLength) {
      return context.tr(
        'يجب ألا تقل كلمة المرور الجديدة عن 8 أحرف.',
        'The new password must be at least 8 characters.',
      );
    }
    if (utf8.encode(value).length > _maximumBytes) {
      return context.tr(
        'يجب ألا يتجاوز طول كلمة المرور الجديدة 72 بايتًا بترميز UTF-8.',
        'The new password must be at most 72 UTF-8 bytes.',
      );
    }
    if (value == _currentPassword.text) {
      return context.tr(
        'اختر كلمة مرور جديدة تختلف عن كلمة المرور الحالية.',
        'Choose a new password that differs from your current one.',
      );
    }
    return null;
  }

  String? _validateConfirmation(String? value) {
    final empty = _required(value);
    if (empty != null) return empty;
    if (value != _newPassword.text) {
      return context.tr(
        'كلمتا المرور غير متطابقتين.',
        'The passwords do not match.',
      );
    }
    return null;
  }

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final token = widget.session.token;
    if (token == null || token.isEmpty) {
      _showMessage(
        context.tr(
          'انتهت جلستك. سجّل الدخول مجددًا.',
          'Your session expired. Sign in again.',
        ),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      await ApiClient.changePassword(
        token: token,
        currentPassword: _currentPassword.text,
        newPassword: _newPassword.text,
      );
      if (!mounted) return;
      _currentPassword.clear();
      _newPassword.clear();
      _confirmPassword.clear();
      setState(() => _saving = false);
      _showMessage(
        context.tr(
          'تم تغيير كلمة المرور بنجاح.',
          'Password changed successfully.',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showMessage(_friendlyError(error));
    }
  }

  String _friendlyError(Object error) {
    final message = error is ApiException ? error.message : error.toString();
    if (message.toLowerCase().startsWith('current password is incorrect')) {
      return context.tr('كلمة المرور الحالية غير صحيحة.', message);
    }
    if (message.startsWith('newPassword must be at least')) {
      return context.tr('يجب ألا تقل كلمة المرور الجديدة عن 8 أحرف.', message);
    }
    if (message.startsWith('newPassword must be at most')) {
      return context.tr(
        'يجب ألا يتجاوز طول كلمة المرور الجديدة 72 بايتًا بترميز UTF-8.',
        message,
      );
    }
    if (message.startsWith('newPassword must differ')) {
      return context.tr(
        'اختر كلمة مرور جديدة تختلف عن كلمة المرور الحالية.',
        message,
      );
    }
    return message;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShifaColors.background,
    appBar: AppBar(
      title: Text(context.tr('تغيير كلمة المرور', 'Change password')),
      backgroundColor: ShifaColors.surface,
      surfaceTintColor: ShifaColors.surface,
    ),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.tr(
                      'أدخل كلمة المرور الحالية واختر كلمة مرور جديدة لحسابك.',
                      'Enter your current password and choose a new password for your account.',
                    ),
                    style: TextStyle(color: shifaMuted, height: 1.5),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    key: const ValueKey('current-password'),
                    controller: _currentPassword,
                    obscureText: true,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(
                      labelText: context.tr(
                        'كلمة المرور الحالية',
                        'Current password',
                      ),
                      border: const OutlineInputBorder(),
                    ),
                    validator: _required,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('new-password'),
                    controller: _newPassword,
                    obscureText: true,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: InputDecoration(
                      labelText: context.tr(
                        'كلمة المرور الجديدة',
                        'New password',
                      ),
                      helperText: context.tr(
                        '8 أحرف على الأقل، وبحد أقصى 72 بايتًا بترميز UTF-8.',
                        'At least 8 characters and no more than 72 UTF-8 bytes.',
                      ),
                      border: const OutlineInputBorder(),
                    ),
                    validator: _validateNewPassword,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('confirm-password'),
                    controller: _confirmPassword,
                    obscureText: true,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: InputDecoration(
                      labelText: context.tr(
                        'تأكيد كلمة المرور الجديدة',
                        'Confirm new password',
                      ),
                      border: const OutlineInputBorder(),
                    ),
                    validator: _validateConfirmation,
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    key: const ValueKey('submit-password-change'),
                    onPressed: _saving ? null : _submit,
                    icon: _saving
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.lock_reset_outlined),
                    label: Text(
                      context.tr(
                        'حفظ كلمة المرور الجديدة',
                        'Save new password',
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
