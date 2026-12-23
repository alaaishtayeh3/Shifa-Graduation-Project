import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../services/api_client.dart';
import '../../services/api_http.dart';
import '../../services/auth_session.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';

/// A patient deletes their own account. The server erases their personal and health
/// details and keeps order records, which pharmacies need.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _password = TextEditingController();
  bool _understood = false;
  bool _deleting = false;
  bool _showPassword = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('حذف الحساب نهائيًا؟', 'Delete the account for good?')),
        content: Text(
          context.tr(
            'لا يمكن استرجاع الحساب أو بياناته بعد الحذف.',
            'The account and its data cannot be brought back afterwards.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.tr('إلغاء', 'Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ShifaColors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.tr('احذف', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await ApiHttp.send(
        'DELETE',
        '/profile',
        body: {
          'confirm': 'DELETE',
          if (_password.text.isNotEmpty) 'password': _password.text,
        },
      );
      if (!mounted) return;
      final navigator = Navigator.of(context);
      final message = context.tr(
        'تم حذف حسابك. نتمنى لك دوام الصحة.',
        'Your account was deleted. We wish you good health.',
      );
      final messenger = ScaffoldMessenger.of(context);
      await AuthSession.instance.signOut();
      navigator.pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false);
      messenger.showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _deleting = false;
        _error = _friendly(error);
      });
    }
  }

  String _friendly(Object error) {
    final status = error is ApiException ? error.statusCode : null;
    return switch (status) {
      401 => context.tr('كلمة المرور غير صحيحة.', 'The password is incorrect.'),
      400 => context.tr(
        'اكتب كلمة المرور لتأكيد الحذف.',
        'Type your password to confirm.',
      ),
      409 => context.tr(
        'لديك طلبات قيد التنفيذ. انتظر انتهاءها أو ألغِها، ثم احذف الحساب.',
        'You have orders in progress. Wait for them to finish or cancel them, then delete the account.',
      ),
      403 => context.tr(
        'حسابات الصيدليات والإدارة يحذفها مدير المنصة.',
        'Pharmacy and admin accounts are deleted by the platform administrator.',
      ),
      _ => errorText(context, error),
    };
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShifaColors.background,
    appBar: AppBar(title: Text(context.tr('حذف الحساب', 'Delete account'))),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(ShifaSpacing.md),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionCard(
                color: ShifaColors.errorContainer,
                borderColor: ShifaColors.error.withValues(alpha: .35),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.warning_amber_rounded, color: ShifaColors.error),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        context.tr(
                          'الحذف نهائي ولا يمكن التراجع عنه.',
                          'Deletion is final and cannot be undone.',
                        ),
                        style: TextStyle(
                          color: ShifaColors.error,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: ShifaSpacing.sm),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Line(
                      icon: Icons.delete_outline_rounded,
                      color: ShifaColors.error,
                      title: context.tr('سيُحذف', 'Deleted'),
                      text: context.tr(
                        'اسمك وبريدك وهاتفك، عناوينك، تذكيرات الأدوية، صندوق أدويتك، ملفات أطفالك وتطعيماتهم، منشوراتك وتعليقاتك في المنتدى، ونقاط المكافآت.',
                        'Your name, email and phone, addresses, medicine reminders, home medicine box, your children and their vaccinations, your forum posts and comments, and reward points.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    _Line(
                      icon: Icons.inventory_2_outlined,
                      color: shifaMuted,
                      title: context.tr('يبقى بلا اسم', 'Kept without your name'),
                      text: context.tr(
                        'سجل الطلبات والوصفات والتبرعات والتقييمات، لأن الصيدليات تحتاجه.',
                        'Order, prescription, donation and rating records, which pharmacies need.',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: ShifaSpacing.sm),
              TextField(
                controller: _password,
                obscureText: !_showPassword,
                enabled: !_deleting,
                decoration: InputDecoration(
                  labelText: context.tr('كلمة المرور', 'Password'),
                  helperText: context.tr(
                    'إن كنت تدخل بجوجل أو فيسبوك فقط، اتركها فارغة.',
                    'If you only sign in with Google or Facebook, leave it empty.',
                  ),
                  helperMaxLines: 2,
                  suffixIcon: IconButton(
                    tooltip: _showPassword
                        ? context.tr('إخفاء كلمة المرور', 'Hide password')
                        : context.tr('إظهار كلمة المرور', 'Show password'),
                    onPressed: () =>
                        setState(() => _showPassword = !_showPassword),
                    icon: Icon(
                      _showPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
              ),
              CheckboxListTile(
                value: _understood,
                onChanged: _deleting
                    ? null
                    : (value) => setState(() => _understood = value ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  context.tr(
                    'أفهم أن الحذف لا يمكن التراجع عنه.',
                    'I understand that deletion cannot be undone.',
                  ),
                ),
              ),
              if (_error != null) ...[
                Text(
                  _error!,
                  style: TextStyle(
                    color: ShifaColors.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: ShifaColors.error,
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: !_understood || _deleting ? null : _delete,
                icon: _deleting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.delete_forever_outlined),
                label: Text(context.tr('حذف حسابي', 'Delete my account')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line({
    required this.icon,
    required this.color,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, color: color, size: 20),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(color: shifaInk, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 3),
            Text(text, style: TextStyle(color: shifaMuted, height: 1.5)),
          ],
        ),
      ),
    ],
  );
}
