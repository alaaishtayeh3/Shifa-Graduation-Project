import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/json_helpers.dart';
import '../../models/medicine.dart';
import '../../models/reminder.dart';
import '../../services/api_client.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';

/// Opens the add/edit form for a reminder. Returns true when something was saved.
Future<bool> showReminderForm(
  BuildContext context, {
  Reminder? existing,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ReminderForm(existing: existing),
      ),
    ),
  );
  return saved ?? false;
}

class ReminderForm extends StatefulWidget {
  const ReminderForm({super.key, this.existing});

  final Reminder? existing;

  @override
  State<ReminderForm> createState() => _ReminderFormState();
}

class _ReminderFormState extends State<ReminderForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _dosage;
  late final TextEditingController _doses;
  late final TextEditingController _notes;
  Medicine? _medicine;
  late List<String> _times;
  DateTime? _end;
  bool _saving = false;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final r = widget.existing;
    _name = TextEditingController(text: r?.medicineName ?? '');
    _dosage = TextEditingController(text: r?.dosage ?? '');
    _doses = TextEditingController(text: r?.dosesRemaining?.toString() ?? '');
    _notes = TextEditingController(text: r?.notes ?? '');
    _times = [...?r?.times];
    _end = r?.endDate == null ? null : DateTime.tryParse(r!.endDate!);
  }

  @override
  void dispose() {
    _name.dispose();
    _dosage.dispose();
    _doses.dispose();
    _notes.dispose();
    super.dispose();
  }

  String _hhmm(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  Future<void> _addTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
    );
    if (picked == null) return;
    final value = _hhmm(picked);
    if (_times.contains(value)) return;
    setState(() => _times = [..._times, value]..sort());
  }

  Future<void> _pickEnd() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _end ?? now.add(const Duration(days: 7)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 2)),
    );
    if (picked != null) setState(() => _end = picked);
  }

  Future<void> _save() async {
    if (_formKey.currentState?.validate() != true || _saving) return;
    if (_times.isEmpty) {
      showMessage(
        context,
        context.tr(
          'أضف وقتًا واحدًا على الأقل للجرعة.',
          'Add at least one dose time.',
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final doses = int.tryParse(_doses.text.trim());
    try {
      if (_editing) {
        await RemindersApi.update(widget.existing!.id, {
          'medicineName': _name.text.trim(),
          if (_medicine != null) 'medicineId': int.tryParse(_medicine!.id),
          'dosage': _dosage.text.trim().isEmpty ? null : _dosage.text.trim(),
          'times': _times,
          'endDate': _end == null ? null : apiDate(_end!),
          'dosesRemaining': doses,
          'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        });
      } else {
        await RemindersApi.create(
          medicineId: _medicine == null ? null : int.tryParse(_medicine!.id),
          medicineName: _name.text.trim(),
          dosage: _dosage.text.trim(),
          times: _times,
          endDate: _end == null ? null : apiDate(_end!),
          dosesRemaining: doses,
          notes: _notes.text.trim(),
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _editing
                ? context.tr('تعديل التذكير', 'Edit reminder')
                : context.tr('تذكير جديد', 'New reminder'),
            style: TextStyle(
              color: shifaInk,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 16),
          Autocomplete<Medicine>(
            initialValue: TextEditingValue(text: _name.text),
            displayStringForOption: (m) => m.name,
            optionsBuilder: (value) async {
              final query = value.text.trim();
              if (query.length < 2) return const <Medicine>[];
              try {
                return await ApiClient.fetchMedicines(query);
              } catch (_) {
                return const <Medicine>[];
              }
            },
            onSelected: (m) {
              _medicine = m;
              _name.text = m.name;
            },
            fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
                TextFormField(
                  controller: controller,
                  focusNode: focusNode,
                  decoration: InputDecoration(
                    labelText: context.tr('اسم الدواء', 'Medicine name'),
                    helperText: context.tr(
                      'ابدأ بالكتابة لاختيار دواء من الكتالوج، أو اكتب أي اسم.',
                      'Start typing to pick a catalog medicine, or type any name.',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (text) {
                    _name.text = text;
                    if (_medicine != null && _medicine!.name != text) {
                      _medicine = null;
                    }
                  },
                  validator: (value) => value == null || value.trim().isEmpty
                      ? context.tr(
                          'أدخل اسم الدواء.',
                          'Enter the medicine name.',
                        )
                      : null,
                ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _dosage,
            decoration: InputDecoration(
              labelText: context.tr('الجرعة (اختياري)', 'Dose (optional)'),
              hintText: context.tr('مثال: قرص واحد', 'e.g. 1 tablet'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            context.tr('أوقات الجرعات', 'Dose times'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final time in _times)
                InputChip(
                  label: Text(time, textDirection: TextDirection.ltr),
                  onDeleted: () => setState(
                    () => _times = _times.where((t) => t != time).toList(),
                  ),
                ),
              ActionChip(
                avatar: const Icon(Icons.add_alarm_rounded, size: 18),
                label: Text(context.tr('إضافة وقت', 'Add a time')),
                onPressed: _addTime,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickEnd,
                  icon: const Icon(Icons.event_outlined),
                  label: Text(
                    _end == null
                        ? context.tr(
                            'تاريخ الانتهاء (اختياري)',
                            'End date (optional)',
                          )
                        : context.tr(
                            'ينتهي في ${ltr(formatDate(_end))}',
                            'Ends ${ltr(formatDate(_end))}',
                          ),
                  ),
                ),
              ),
              if (_end != null)
                IconButton(
                  tooltip: context.tr('إزالة تاريخ الانتهاء', 'Clear end date'),
                  onPressed: () => setState(() => _end = null),
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _doses,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: context.tr(
                'عدد الجرعات المتبقية (اختياري)',
                'Doses left (optional)',
              ),
              helperText: context.tr(
                'نذكّرك قبل أن تنفد الجرعات.',
                'We warn you before you run out.',
              ),
              border: const OutlineInputBorder(),
            ),
            validator: (value) {
              final text = value?.trim() ?? '';
              if (text.isEmpty) return null;
              final n = int.tryParse(text);
              return n == null || n < 0
                  ? context.tr('أدخل رقمًا صحيحًا.', 'Enter a whole number.')
                  : null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _notes,
            maxLength: 500,
            decoration: InputDecoration(
              labelText: context.tr('ملاحظات (اختياري)', 'Notes (optional)'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _saving
                    ? null
                    : () => Navigator.of(context).pop(false),
                child: Text(context.tr('تراجع', 'Cancel')),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(context.tr('حفظ', 'Save')),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
