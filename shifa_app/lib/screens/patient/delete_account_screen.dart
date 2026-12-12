import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/not_connected_notice.dart';

/// The confirmation steps for deleting an account. The server cannot delete one
/// yet, so the final button changes nothing and says so.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  bool _understood = false;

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
              NotConnectedNotice(
                context.tr(
                  'حذف الحساب غير مربوط بالخادم بعد: لن يُحذف شيء.',
                  'Account deletion is not connected to the server yet: nothing will be deleted.',
                ),
              ),
              Text(
                context.tr(
                  'عند تفعيله، سيشمل الحذف ملفك الشخصي وعناوينك وتذكيراتك. قد تحتفظ الصيدليات بسجل الطلبات كما يوجبه القانون.',
                  'Once enabled, deletion will cover your profile, addresses and reminders. Pharmacies may keep order records where the law requires.',
                ),
              ),
              CheckboxListTile(
                value: _understood,
                onChanged: (value) =>
                    setState(() => _understood = value ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  context.tr(
                    'أفهم أن الحذف لا يمكن التراجع عنه.',
                    'I understand that deletion cannot be undone.',
                  ),
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ShifaColors.error,
                ),
                onPressed: !_understood
                    ? null
                    : () => showMessage(
                        context,
                        context.tr(
                          'لم يُحذف حسابك: الخدمة غير مربوطة بعد.',
                          'Your account was not deleted: the service is not connected yet.',
                        ),
                      ),
                child: Text(context.tr('حذف حسابي', 'Delete my account')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
