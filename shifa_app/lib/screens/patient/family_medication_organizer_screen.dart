import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../services/auth_session.dart';
import '../../services/family_store.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// Medicine times for each family member, as copied by the user from a
/// prescription or label. The app never suggests a medicine, a dose or a time.
class FamilyMedicationOrganizerScreen extends StatefulWidget {
  const FamilyMedicationOrganizerScreen({super.key});

  @override
  State<FamilyMedicationOrganizerScreen> createState() =>
      _FamilyMedicationOrganizerScreenState();
}

class _FamilyMedicationOrganizerScreenState
    extends State<FamilyMedicationOrganizerScreen> {
  final _owner = AuthSession.instance.user?.id ?? 'guest';
  List<FamilyMember>? _members;
  int _selected = 0;
  bool _largeText = false;

  @override
  void initState() {
    super.initState();
    FamilyStore.load(_owner).then((members) {
      if (mounted) setState(() => _members = members);
    });
  }

  void _change(VoidCallback change) {
    setState(change);
    FamilyStore.save(_owner, _members!);
  }

  Future<void> _addMember() async {
    final values = await showDialog<List<String>>(
      context: context,
      builder: (_) => _FieldsDialog(
        title: context.tr('إضافة فرد من العائلة', 'Add a family member'),
        labels: [
          context.tr('الاسم', 'Name'),
          context.tr('صلة القرابة (اختياري)', 'Relationship (optional)'),
        ],
        required: const [0],
      ),
    );
    if (values == null || !mounted) return;
    _change(() {
      _members!.add(FamilyMember(name: values[0], relationship: values[1]));
      _selected = _members!.length - 1;
    });
  }

  Future<void> _addPlan(FamilyMember member) async {
    final values = await showDialog<List<String>>(
      context: context,
      builder: (_) => _FieldsDialog(
        title: context.tr(
          'إضافة موعد: ${member.name}',
          'Add a time: ${member.name}',
        ),
        labels: [
          context.tr('اسم الدواء', 'Medicine name'),
          context.tr('الموعد كما هو مكتوب', 'Time, as written'),
          context.tr('التعليمات (اختياري)', 'Instructions (optional)'),
          context.tr('المصدر (وصفة أو ملصق)', 'Source (prescription or label)'),
        ],
        required: const [0, 1, 3],
        note: context.tr(
          'انقل المعلومات من الوصفة أو ملصق الصيدلية كما هي.',
          'Copy these exactly from the prescription or pharmacy label.',
        ),
      ),
    );
    if (values == null || !mounted) return;
    _change(
      () => member.plans.add(
        FamilyPlan(
          medicineName: values[0],
          time: values[1],
          instructions: values[2],
          source: values[3],
        ),
      ),
    );
  }

  Future<void> _removeMember(FamilyMember member) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(
          context.tr('حذف ${member.name}؟', 'Delete ${member.name}?'),
        ),
        content: Text(
          context.tr(
            'ستُحذف مواعيده وسجله من هذا الجهاز.',
            'Their times and history will be removed from this device.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(context.tr('تراجع', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(context.tr('حذف', 'Delete')),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    _change(() {
      _members!.remove(member);
      _selected = 0;
    });
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  static String _when(DateTime t) =>
      '${t.year}-${_two(t.month)}-${_two(t.day)} ${_two(t.hour)}:${_two(t.minute)}';

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('منظّم أدوية العائلة', 'Family organizer'),
    selectedIndex: 4,
    child: MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(_largeText ? 1.25 : 1)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeading(
            title: context.tr(
              'منظّم أدوية العائلة',
              'Family medication organizer',
            ),
            subtitle: context.tr(
              'مواعيد منفصلة لكل فرد، تنقلها من الوصفة أو الملصق.',
              'Separate times for each person, copied from their prescription or label.',
            ),
          ),
          SectionCard(
            child: Text(
              context.tr(
                'تُحفظ هذه البيانات على هذا الجهاز فقط، ولا تُرسل إلى الخادم. لا تستخدمه على جهاز مشترك مع غرباء.',
                'This data is saved on this device only and is not sent to the server. Do not use it on a device shared with strangers.',
              ),
            ),
          ),
          Wrap(
            spacing: ShifaSpacing.xs,
            runSpacing: ShifaSpacing.xs,
            children: [
              for (var i = 0; i < (_members?.length ?? 0); i++)
                ChoiceChip(
                  label: Text(
                    [
                      _members![i].name,
                      if (_members![i].relationship.isNotEmpty)
                        _members![i].relationship,
                    ].join(' · '),
                  ),
                  selected: i == _selected,
                  selectedColor: ShifaColors.selectedSurface,
                  onSelected: (_) => setState(() => _selected = i),
                ),
              ActionChip(
                avatar: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: Text(context.tr('إضافة فرد', 'Add person')),
                onPressed: _members == null ? null : _addMember,
              ),
              FilterChip(
                avatar: const Icon(Icons.text_fields_rounded, size: 18),
                label: Text(context.tr('خط كبير', 'Large text')),
                selected: _largeText,
                onSelected: (value) => setState(() => _largeText = value),
              ),
            ],
          ),
          const SizedBox(height: ShifaSpacing.md),
          if (_members == null)
            const Center(child: CircularProgressIndicator())
          else if (_members!.isEmpty)
            EmptyState(
              icon: Icons.family_restroom_rounded,
              title: context.tr('لم تضف أحدًا بعد.', 'Nobody added yet.'),
              actionLabel: context.tr('إضافة أول فرد', 'Add the first person'),
              onAction: _addMember,
            )
          else
            ..._schedule(context, _members![_selected]),
        ],
      ),
    ),
  );

  List<Widget> _schedule(BuildContext context, FamilyMember member) => [
    Row(
      children: [
        Expanded(
          child: Text(
            context.tr('جدول ${member.name}', "${member.name}'s schedule"),
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        IconButton(
          tooltip: context.tr('حذف هذا الفرد', 'Delete this person'),
          onPressed: () => _removeMember(member),
          icon: const Icon(Icons.delete_outline_rounded),
        ),
        IconButton.filledTonal(
          tooltip: context.tr('إضافة موعد', 'Add a time'),
          onPressed: () => _addPlan(member),
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    ),
    const SizedBox(height: ShifaSpacing.sm),
    if (member.plans.isEmpty)
      SectionCard(
        child: Text(context.tr('لا توجد مواعيد بعد.', 'No times yet.')),
      ),
    for (final plan in member.plans)
      SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${plan.medicineName} · ${plan.time}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  tooltip: context.tr('حذف الموعد', 'Remove this time'),
                  onPressed: () => _change(() => member.plans.remove(plan)),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            if (plan.instructions.isNotEmpty) Text(plan.instructions),
            Text(
              '${context.tr('المصدر', 'Source')}: ${plan.source}',
              style: TextStyle(color: ShifaColors.textSecondary),
            ),
            const SizedBox(height: ShifaSpacing.sm),
            FilledButton.tonalIcon(
              onPressed: () => _change(
                () => member.doses.insert(
                  0,
                  FamilyDose(
                    medicineName: plan.medicineName,
                    takenAt: DateTime.now(),
                  ),
                ),
              ),
              icon: const Icon(Icons.check_circle_outline_rounded),
              label: Text(context.tr('تم أخذه الآن', 'Taken now')),
            ),
          ],
        ),
      ),
    if (member.doses.isNotEmpty) ...[
      Text(
        context.tr('السجل', 'History'),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      for (final dose in member.doses.take(10))
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.done_rounded, color: ShifaColors.success),
          title: Text(dose.medicineName),
          subtitle: Text(_when(dose.takenAt)),
        ),
    ],
  ];
}

/// A small form. Pops the trimmed values, or null when cancelled.
class _FieldsDialog extends StatefulWidget {
  const _FieldsDialog({
    required this.title,
    required this.labels,
    required this.required,
    this.note,
  });

  final String title;
  final List<String> labels;
  final List<int> required;
  final String? note;

  @override
  State<_FieldsDialog> createState() => _FieldsDialogState();
}

class _FieldsDialogState extends State<_FieldsDialog> {
  late final _fields = [
    for (var i = 0; i < widget.labels.length; i++) TextEditingController(),
  ];

  @override
  void dispose() {
    for (final field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < widget.labels.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: ShifaSpacing.sm),
              child: TextField(
                controller: _fields[i],
                autofocus: i == 0,
                decoration: InputDecoration(labelText: widget.labels[i]),
              ),
            ),
          if (widget.note != null)
            Text(
              widget.note!,
              style: TextStyle(color: ShifaColors.textSecondary),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.tr('تراجع', 'Cancel')),
      ),
      FilledButton(
        onPressed: () {
          if (widget.required.any((i) => _fields[i].text.trim().isEmpty)) {
            return;
          }
          Navigator.pop(context, [for (final f in _fields) f.text.trim()]);
        },
        child: Text(context.tr('إضافة', 'Add')),
      ),
    ],
  );
}
