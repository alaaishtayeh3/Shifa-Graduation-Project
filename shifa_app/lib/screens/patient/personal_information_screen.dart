import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/user_profile.dart';
import '../../services/api_client.dart';
import '../../services/auth_session.dart';
import '../../theme_tokens.dart';

class PersonalInformationScreen extends StatefulWidget {
  const PersonalInformationScreen({super.key, required this.session});

  final AuthSession session;

  @override
  State<PersonalInformationScreen> createState() =>
      _PersonalInformationScreenState();
}

class _PersonalInformationScreenState extends State<PersonalInformationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _dateOfBirth = TextEditingController();
  final _avatarUrl = TextEditingController();
  UserProfile? _profile;
  bool _loading = true;
  bool _saving = false;
  bool _editing = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadProfile();
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _dateOfBirth.dispose();
    _avatarUrl.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final token = widget.session.token;
    if (token == null || token.isEmpty) {
      setState(() {
        _loading = false;
        _loadError = context.tr(
          'سجّل الدخول مجددًا لعرض معلوماتك.',
          'Sign in again to view your information.',
        );
      });
      return;
    }
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final profile = await ApiClient.fetchProfile(token);
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _editing = false;
        _loading = false;
      });
      _copyProfileToFields(profile);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = _localizedError(context, error, loading: true);
      });
    }
  }

  void _copyProfileToFields(UserProfile profile) {
    _name.text = profile.name;
    _phone.text = profile.phone ?? '';
    _dateOfBirth.text = profile.dateOfBirth ?? '';
    _avatarUrl.text = profile.avatarUrl ?? '';
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    final token = widget.session.token;
    if (token == null || token.isEmpty) {
      _showMessage(
        context.tr(
          'انتهت الجلسة. سجّل الدخول مجددًا.',
          'Your session expired. Sign in again.',
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final updated = await ApiClient.updateProfile(token, {
        'name': _name.text.trim(),
        'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        'dateOfBirth': _dateOfBirth.text.isEmpty ? null : _dateOfBirth.text,
        'avatarUrl': _avatarUrl.text.trim().isEmpty
            ? null
            : _avatarUrl.text.trim(),
      });
      if (!mounted) return;
      widget.session.applyProfile(updated);
      setState(() {
        _profile = updated;
        _editing = false;
        _saving = false;
      });
      _copyProfileToFields(updated);
      _showMessage(
        context.tr('تم حفظ معلوماتك الشخصية.', 'Personal information saved.'),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showMessage(_localizedError(context, error));
    }
  }

  void _cancelEditing() {
    final profile = _profile;
    if (profile == null) return;
    _copyProfileToFields(profile);
    setState(() => _editing = false);
  }

  Future<void> _chooseDate() async {
    final now = DateTime.now();
    final parsed = DateTime.tryParse(_dateOfBirth.text);
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1000),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    _dateOfBirth.text =
        '${picked.year.toString().padLeft(4, '0')}-'
        '${picked.month.toString().padLeft(2, '0')}-'
        '${picked.day.toString().padLeft(2, '0')}';
    setState(() {});
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF8FBF9),
    appBar: AppBar(
      title: Text(context.tr('المعلومات الشخصية', 'Personal information')),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
    ),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: shifaGreen),
                )
              : _loadError != null
              ? _LoadError(message: _loadError!, onRetry: _loadProfile)
              : _profile == null
              ? _LoadError(
                  message: context.tr(
                    'لم نعثر على معلومات الحساب.',
                    'Account information was not found.',
                  ),
                  onRetry: _loadProfile,
                )
              : _content(_profile!),
        ),
      ),
    ),
  );

  Widget _content(UserProfile profile) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFE6EFEA)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: _editing ? _editForm(profile) : _readOnlyProfile(profile),
      ),
    ),
  );

  Widget _readOnlyProfile(UserProfile profile) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Center(child: _avatar(profile.avatarUrl)),
      const SizedBox(height: 16),
      _ProfileValue(
        label: context.tr('الاسم', 'Full name'),
        value: profile.name,
      ),
      _ProfileValue(
        label: context.tr('البريد الإلكتروني', 'Email'),
        value: profile.email,
      ),
      _ProfileValue(
        label: context.tr('نوع الحساب', 'Account type'),
        value: _roleLabel(profile.role),
      ),
      _ProfileValue(
        label: context.tr('رقم الهاتف', 'Phone number'),
        value: _available(profile.phone),
      ),
      _ProfileValue(
        label: context.tr('تاريخ الميلاد', 'Date of birth'),
        value: _available(profile.dateOfBirth),
      ),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: () => setState(() => _editing = true),
        icon: const Icon(Icons.edit_outlined),
        label: Text(context.tr('تعديل المعلومات', 'Edit information')),
      ),
    ],
  );

  Widget _editForm(UserProfile profile) => Form(
    key: _formKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: _avatar(_avatarUrl.text)),
        const SizedBox(height: 16),
        Text(
          context.tr('البريد الإلكتروني', 'Email'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        SelectableText(profile.email, textDirection: TextDirection.ltr),
        const SizedBox(height: 14),
        Text(
          context.tr('نوع الحساب', 'Account type'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(_roleLabel(profile.role)),
        const SizedBox(height: 14),
        TextFormField(
          key: const ValueKey('profile-name'),
          controller: _name,
          maxLength: 120,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: context.tr('الاسم', 'Full name'),
          ),
          validator: (value) {
            final name = value?.trim() ?? '';
            if (name.isEmpty || name.length > 120) {
              return context.tr(
                'أدخل اسمًا من 1 إلى 120 حرفًا.',
                'Enter a name between 1 and 120 characters.',
              );
            }
            return null;
          },
        ),
        const SizedBox(height: 8),
        TextFormField(
          key: const ValueKey('profile-phone'),
          controller: _phone,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: context.tr(
              'رقم الهاتف (اختياري)',
              'Phone number (optional)',
            ),
          ),
          validator: (value) {
            final phone = value?.trim() ?? '';
            if (phone.isEmpty) return null;
            final digits = phone.replaceAll(RegExp(r'\D'), '');
            if (!RegExp(r'^\+?[0-9][0-9\s().-]*$').hasMatch(phone) ||
                digits.length < 7 ||
                digits.length > 15) {
              return context.tr(
                'أدخل رقمًا صحيحًا من 7 إلى 15 رقمًا.',
                'Enter a valid phone number with 7 to 15 digits.',
              );
            }
            return null;
          },
        ),
        const SizedBox(height: 8),
        TextFormField(
          key: const ValueKey('profile-date-of-birth'),
          controller: _dateOfBirth,
          readOnly: true,
          onTap: _chooseDate,
          decoration: InputDecoration(
            labelText: context.tr(
              'تاريخ الميلاد (اختياري)',
              'Date of birth (optional)',
            ),
            hintText: 'YYYY-MM-DD',
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: _chooseDate,
                  icon: const Icon(Icons.calendar_month_outlined),
                  tooltip: context.tr('اختيار التاريخ', 'Choose date'),
                ),
                if (_dateOfBirth.text.isNotEmpty)
                  IconButton(
                    onPressed: () => setState(() => _dateOfBirth.clear()),
                    icon: const Icon(Icons.clear),
                    tooltip: context.tr('مسح التاريخ', 'Clear date'),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          key: const ValueKey('profile-avatar-url'),
          controller: _avatarUrl,
          keyboardType: TextInputType.url,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(
            labelText: context.tr(
              'رابط الصورة الشخصية (اختياري)',
              'Profile photo URL (optional)',
            ),
            helperText: context.tr(
              'استخدم رابط HTTPS للصورة.',
              'Use an HTTPS image URL.',
            ),
          ),
          validator: (value) {
            final raw = value?.trim() ?? '';
            if (raw.isEmpty) return null;
            final uri = Uri.tryParse(raw);
            if (uri == null ||
                uri.scheme != 'https' ||
                uri.host.isEmpty ||
                uri.userInfo.isNotEmpty) {
              return context.tr(
                'يجب أن يكون الرابط صالحًا وآمنًا (HTTPS).',
                'Enter a valid HTTPS URL.',
              );
            }
            return null;
          },
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _saving ? null : _saveProfile,
          child: _saving
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(context.tr('حفظ التغييرات', 'Save changes')),
        ),
        TextButton(
          onPressed: _saving ? null : _cancelEditing,
          child: Text(context.tr('إلغاء', 'Cancel')),
        ),
      ],
    ),
  );

  Widget _avatar(String? value) {
    final url = value?.trim() ?? '';
    return CircleAvatar(
      radius: 42,
      backgroundColor: const Color(0xFFEAF6F0),
      backgroundImage: url.startsWith('https://') ? NetworkImage(url) : null,
      onBackgroundImageError: url.startsWith('https://') ? (_, _) {} : null,
      child: url.startsWith('https://')
          ? null
          : const Icon(
              Icons.person_outline_rounded,
              color: shifaDeepGreen,
              size: 42,
            ),
    );
  }

  String _available(String? value) => value == null || value.isEmpty
      ? context.tr('غير متاح', 'Not provided')
      : value;

  String _roleLabel(String role) => switch (role) {
    'patient' => context.tr('مريض', 'Patient'),
    'pharmacy_admin' => context.tr('مدير صيدلية', 'Pharmacy admin'),
    'platform_admin' => context.tr('مدير النظام', 'Platform admin'),
    _ => role,
  };

  String _localizedError(
    BuildContext context,
    Object error, {
    bool loading = false,
  }) {
    final status = error is ApiException ? error.statusCode : null;
    if (status == 401) {
      return context.tr(
        'انتهت الجلسة. سجّل الدخول مجددًا.',
        'Your session expired. Sign in again.',
      );
    }
    if (status == 400) {
      return context.tr(
        'تحقق من البيانات المدخلة وحاول مجددًا.',
        'Check the information and try again.',
      );
    }
    return loading
        ? context.tr(
            'تعذر تحميل المعلومات الشخصية.',
            'Could not load personal information.',
          )
        : context.tr(
            'تعذر حفظ المعلومات. حاول مجددًا.',
            'Could not save your information. Please try again.',
          );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: Text(context.tr('إعادة المحاولة', 'Retry')),
          ),
        ],
      ),
    ),
  );
}

class _ProfileValue extends StatelessWidget {
  const _ProfileValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: shifaMuted, fontSize: 12)),
        const SizedBox(height: 4),
        SelectableText(
          value,
          style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
