import 'package:flutter/material.dart';

import '../l10n/app_locale.dart';
import '../theme_tokens.dart';
import 'common_widgets.dart';

/// One text box of a [showFormDialog].
class FieldSpec {
  const FieldSpec(
    this.key,
    this.label, {
    this.initial = '',
    this.required = true,
    this.lines = 1,
    this.maxLength,
    this.keyboard,
    this.obscure = false,
    this.leftToRight = false,
    this.validator,
  });

  final String key;
  final String label;
  final String initial;
  final bool required;
  final int lines;
  final int? maxLength;
  final TextInputType? keyboard;
  final bool obscure;
  final bool leftToRight;

  /// An extra check of a filled-in value; returns what is wrong, or null.
  final String? Function(String value)? validator;
}

/// A form in a dialog. [onSubmit] gets the trimmed values by field key; the dialog
/// stays open and shows the error if it fails. True once it has been saved.
///
/// [extra] adds controls that are not text boxes (switches, drop-downs); call its
/// `refresh` after changing their value.
Future<bool> showFormDialog(
  BuildContext context, {
  required String title,
  required String submitLabel,
  required List<FieldSpec> fields,
  required Future<void> Function(Map<String, String> values) onSubmit,
  List<Widget> Function(BuildContext context, VoidCallback refresh)? extra,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _FormDialog(
        title: title,
        submitLabel: submitLabel,
        fields: fields,
        onSubmit: onSubmit,
        extra: extra,
      ),
    ) ??
    false;

class _FormDialog extends StatefulWidget {
  const _FormDialog({
    required this.title,
    required this.submitLabel,
    required this.fields,
    required this.onSubmit,
    this.extra,
  });

  final String title;
  final String submitLabel;
  final List<FieldSpec> fields;
  final Future<void> Function(Map<String, String> values) onSubmit;
  final List<Widget> Function(BuildContext context, VoidCallback refresh)? extra;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  final _form = GlobalKey<FormState>();
  late final _controllers = {
    for (final field in widget.fields)
      field.key: TextEditingController(text: field.initial),
  };
  bool _saving = false;
  Object? _error;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSubmit({
        for (final MapEntry(:key, :value) in _controllers.entries)
          key: value.text.trim(),
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error;
        });
      }
    }
  }

  String? _check(FieldSpec field, String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) {
      return field.required
          ? context.tr('هذا الحقل مطلوب.', 'This field is required.')
          : null;
    }
    return field.validator?.call(text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SizedBox(
      width: 440,
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: ShifaSpacing.xxs),
              for (final field in widget.fields)
                Padding(
                  padding: const EdgeInsets.only(bottom: ShifaSpacing.sm),
                  child: TextFormField(
                    key: ValueKey('field-${field.key}'),
                    controller: _controllers[field.key],
                    maxLines: field.lines,
                    maxLength: field.maxLength,
                    keyboardType: field.keyboard,
                    obscureText: field.obscure,
                    textDirection: field.leftToRight
                        ? TextDirection.ltr
                        : null,
                    decoration: InputDecoration(
                      labelText: field.label,
                      border: const OutlineInputBorder(),
                    ),
                    validator: (value) => _check(field, value),
                  ),
                ),
              ...?widget.extra?.call(context, () => setState(() {})),
              if (_error != null)
                Text(
                  errorText(context, _error!),
                  style: TextStyle(color: ShifaColors.error),
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(false),
        child: Text(context.tr('تراجع', 'Cancel')),
      ),
      FilledButton(
        onPressed: _saving ? null : _submit,
        child: Text(widget.submitLabel),
      ),
    ],
  );
}
