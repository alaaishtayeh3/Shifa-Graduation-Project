import 'package:flutter/material.dart';

import '../../models/patient_tools.dart';
import '../../theme_tokens.dart';
import '../../widgets/navigation/patient_shell.dart';
import '../../widgets/sample_badge.dart';

class FamilyMedicationOrganizerScreen extends StatefulWidget {
  const FamilyMedicationOrganizerScreen({super.key});

  @override
  State<FamilyMedicationOrganizerScreen> createState() =>
      _FamilyMedicationOrganizerScreenState();
}

class _FamilyMedicationOrganizerScreenState
    extends State<FamilyMedicationOrganizerScreen> {
  final List<FamilyProfile> _members = [
    FamilyProfile(name: 'فرد العائلة ١ (مثال)', relationship: 'بالغ (مثال)'),
    FamilyProfile(name: 'كبير السن (مثال)', relationship: 'كبير سن (مثال)'),
  ];
  FamilyProfile? _selectedMember;
  bool _largeText = false;

  @override
  void initState() {
    super.initState();
    _selectedMember = _members.first;
  }

  Future<void> _addMember() async {
    final name = TextEditingController();
    final relation = TextEditingController();
    final result = await showDialog<FamilyProfile>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إضافة ملف عائلي تجريبي'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'اسم عرض تجريبي'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: relation,
              decoration: const InputDecoration(
                labelText: 'صلة القرابة (اختياري)',
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'استخدم بيانات خيالية فقط؛ لا تُدخل أسماء أو معلومات صحية حقيقية في هذه المعاينة.',
              style: TextStyle(color: shifaMuted, fontSize: 12, height: 1.5),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              if (name.text.trim().isEmpty) return;
              Navigator.pop(
                dialogContext,
                FamilyProfile(
                  name: name.text.trim(),
                  relationship: relation.text.trim().isEmpty
                      ? 'فرد عائلة'
                      : relation.text.trim(),
                ),
              );
            },
            child: const Text('إضافة للمعاينة'),
          ),
        ],
      ),
    );
    name.dispose();
    relation.dispose();
    if (result != null && mounted) {
      setState(() {
        _members.add(result);
        _selectedMember = result;
      });
    }
  }

  Future<void> _addMedicationPlan(FamilyProfile member) async {
    final medicine = TextEditingController();
    final time = TextEditingController();
    final instructions = TextEditingController();
    final source = TextEditingController();
    final result = await showDialog<MedicationPlan>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('إضافة موعد مسجل — ${member.name}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: medicine,
                decoration: const InputDecoration(
                  labelText: 'اسم الدواء كما في المصدر',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: time,
                decoration: const InputDecoration(
                  labelText: 'الموعد كما هو مسجل',
                  hintText: 'أدخله من الوصفة أو الملصق',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: instructions,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'التعليمات المسجلة',
                  hintText: 'انقلها حرفيًا من مصدر موثوق',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: source,
                decoration: const InputDecoration(
                  labelText: 'المصدر الموثوق',
                  hintText: 'مثال: وصفة طبية أو ملصق الصيدلية',
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'لا تدخل جرعة أو موعدًا مقترحًا من التطبيق. تُعرض هذه البيانات محليًا في المعاينة فقط.',
                style: TextStyle(color: shifaMuted, fontSize: 12, height: 1.5),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              if (medicine.text.trim().isEmpty ||
                  time.text.trim().isEmpty ||
                  source.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(
                dialogContext,
                MedicationPlan(
                  medicineName: medicine.text.trim(),
                  time: time.text.trim(),
                  instructions: instructions.text.trim(),
                  source: source.text.trim(),
                ),
              );
            },
            child: const Text('إضافة الموعد'),
          ),
        ],
      ),
    );
    medicine.dispose();
    time.dispose();
    instructions.dispose();
    source.dispose();
    if (result != null && mounted) {
      setState(() => member.medicationPlans.add(result));
    }
  }

  void _simulateReminder(FamilyProfile member, MedicationPlan plan) {
    setState(() {
      plan.reminderSentInDemo = true;
      member.log.insert(
        0,
        MedicationLogEntry(
          medicineName: plan.medicineName,
          kind: MedicationLogKind.simulatedReminderSent,
          createdAt: DateTime.now(),
        ),
      );
    });
  }

  void _confirmReminder(FamilyProfile member, MedicationPlan plan) {
    setState(() {
      plan.userConfirmedInDemo = true;
      member.log.insert(
        0,
        MedicationLogEntry(
          medicineName: plan.medicineName,
          kind: MedicationLogKind.userConfirmation,
          createdAt: DateTime.now(),
        ),
      );
    });
  }

  String _timeLabel(DateTime date) =>
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final member = _selectedMember!;
    return PatientShell(
      title: 'منظّم أدوية العائلة',
      selectedIndex: 4,
      child: MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(_largeText ? 1.2 : 1)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 570;
                final heading = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'منظّم أدوية العائلة',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            color: shifaInk,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'جداول منفصلة، ببيانات تدخلها من مصدر موثوق.',
                      style: TextStyle(color: shifaMuted),
                    ),
                  ],
                );
                final seniorButton = OutlinedButton.icon(
                  onPressed: () => setState(() => _largeText = !_largeText),
                  icon: const Icon(Icons.text_fields_rounded),
                  label: Text(
                    _largeText ? 'إيقاف الخط الكبير' : 'وضع كبار السن',
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 52),
                  ),
                );
                return compact
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          heading,
                          const SizedBox(height: 12),
                          seniorButton,
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(child: heading),
                          const SizedBox(width: 12),
                          seniorButton,
                        ],
                      );
              },
            ),
            const SizedBox(height: 13),
            const SampleBadge(),
            const SizedBox(height: 12),
            const _PrivacyNotice(),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'أفراد العائلة',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: shifaInk,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _addMember,
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  label: const Text('إضافة فرد'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _members.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final item = _members[index];
                  return ChoiceChip(
                    label: Text('${item.name} · ${item.relationship}'),
                    selected: identical(item, member),
                    onSelected: (_) => setState(() => _selectedMember = item),
                    selectedColor: const Color(0xFFDCEFE5),
                    labelStyle: TextStyle(
                      color: identical(item, member)
                          ? shifaDeepGreen
                          : shifaMuted,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 18),
            _MemberSchedule(
              member: member,
              largeText: _largeText,
              timeLabel: _timeLabel,
              onAddPlan: () => _addMedicationPlan(member),
              onSendReminder: (plan) => _simulateReminder(member, plan),
              onConfirm: (plan) => _confirmReminder(member, plan),
            ),
            const SizedBox(height: 18),
            _ReminderHistory(member: member, timeLabel: _timeLabel),
            const SizedBox(height: 14),
            const _FutureOptions(),
          ],
        ),
      ),
    );
  }
}

class _MemberSchedule extends StatelessWidget {
  const _MemberSchedule({
    required this.member,
    required this.largeText,
    required this.timeLabel,
    required this.onAddPlan,
    required this.onSendReminder,
    required this.onConfirm,
  });

  final FamilyProfile member;
  final bool largeText;
  final String Function(DateTime) timeLabel;
  final VoidCallback onAddPlan;
  final ValueChanged<MedicationPlan> onSendReminder;
  final ValueChanged<MedicationPlan> onConfirm;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'جدول ${member.name}',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
            ),
          ),
          IconButton.filledTonal(
            onPressed: onAddPlan,
            tooltip: 'إضافة موعد',
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      const SizedBox(height: 10),
      if (member.medicationPlans.isEmpty)
        const Card(
          color: Colors.white,
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              'لا توجد مواعيد دواء مسجلة لهذا الفرد. أضف فقط المعلومات المنقولة من وصفة أو مصدر موثوق.',
              textAlign: TextAlign.center,
              style: TextStyle(color: shifaMuted, height: 1.6),
            ),
          ),
        )
      else
        for (final plan in member.medicationPlans)
          Card(
            color: Colors.white,
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(17),
              side: const BorderSide(color: Color(0xFFE9F0EC)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.medication_outlined, color: shifaGreen),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              plan.medicineName,
                              style: TextStyle(
                                color: shifaInk,
                                fontSize: largeText ? 20 : 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'الموعد المسجل: ${plan.time}',
                              style: TextStyle(
                                color: shifaDeepGreen,
                                fontSize: largeText ? 17 : 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (plan.instructions.isNotEmpty) ...[
                    const SizedBox(height: 9),
                    Text(
                      'التعليمات المسجلة: ${plan.instructions}',
                      style: const TextStyle(color: shifaMuted, height: 1.5),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    'المصدر: ${plan.source}',
                    style: const TextStyle(color: shifaMuted, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  if (!plan.reminderSentInDemo)
                    OutlinedButton.icon(
                      onPressed: () => onSendReminder(plan),
                      icon: const Icon(Icons.notifications_outlined),
                      label: const Text('محاكاة إرسال تذكير'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: Size.fromHeight(largeText ? 58 : 48),
                      ),
                    )
                  else if (!plan.userConfirmedInDemo)
                    FilledButton.tonalIcon(
                      onPressed: () => onConfirm(plan),
                      icon: const Icon(Icons.check_circle_outline_rounded),
                      label: const Text('تأكيد المستخدم (تجريبي)'),
                      style: FilledButton.styleFrom(
                        minimumSize: Size.fromHeight(largeText ? 58 : 48),
                      ),
                    )
                  else
                    const Chip(
                      label: Text('تم تأكيد المستخدم في هذه المعاينة'),
                      avatar: Icon(Icons.check_circle_outline, size: 18),
                    ),
                ],
              ),
            ),
          ),
      const SizedBox(height: 6),
      const Text(
        'المواعيد هنا مدخلة من المستخدم للمعاينة. لا تُنشأ توصيات أو جرعات طبية.',
        style: TextStyle(color: shifaMuted, fontSize: 12, height: 1.5),
      ),
    ],
  );
}

class _ReminderHistory extends StatelessWidget {
  const _ReminderHistory({required this.member, required this.timeLabel});
  final FamilyProfile member;
  final String Function(DateTime) timeLabel;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'التذكيرات والسجل',
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 9),
      if (member.medicationPlans.isNotEmpty)
        Card(
          color: const Color(0xFFEAF6F0),
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              'المواعيد المسجلة القادمة (للمعاينة): ${member.medicationPlans.map((plan) => '${plan.medicineName} — ${plan.time}').join(' · ')}',
              style: const TextStyle(
                color: shifaDeepGreen,
                height: 1.55,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      if (member.log.isEmpty)
        const Text(
          'لا يوجد سجل بعد. ستظهر هنا أحداث المحاكاة مع تمييز الإرسال عن تأكيد المستخدم.',
          style: TextStyle(color: shifaMuted, height: 1.55),
        )
      else
        for (final entry in member.log)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              entry.kind == MedicationLogKind.simulatedReminderSent
                  ? Icons.notifications_active_outlined
                  : Icons.verified_user_outlined,
              color: entry.kind == MedicationLogKind.simulatedReminderSent
                  ? const Color(0xFF5576A8)
                  : shifaGreen,
            ),
            title: Text(
              entry.kind == MedicationLogKind.simulatedReminderSent
                  ? 'تذكير مرسل (محاكاة)'
                  : 'تأكيد المستخدم (تجريبي)',
              style: const TextStyle(
                color: shifaInk,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              '${entry.medicineName} · ${timeLabel(entry.createdAt)} · لا يمثل إشعارًا فعليًا',
              style: const TextStyle(color: shifaMuted, fontSize: 12),
            ),
          ),
    ],
  );
}

class _PrivacyNotice extends StatelessWidget {
  const _PrivacyNotice();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF8E9),
      borderRadius: BorderRadius.circular(15),
    ),
    child: const Text(
      'بيانات العائلة والصحة حساسة. استخدم بيانات خيالية هنا؛ لا يوجد تخزين دائم أو مزامنة أو إدارة صلاحيات، ويجب حماية ملفات الأطفال وكبار السن بعناية عند بناء الخدمة الفعلية.',
      style: TextStyle(color: Color(0xFF78643D), height: 1.55, fontSize: 12),
    ),
  );
}

class _FutureOptions extends StatelessWidget {
  const _FutureOptions();
  @override
  Widget build(BuildContext context) => Column(
    children: [
      const SwitchListTile.adaptive(
        value: false,
        onChanged: null,
        contentPadding: EdgeInsets.zero,
        title: Text('التذكير الصوتي'),
        subtitle: Text('خيار مستقبلي — غير مفعّل في هذه المعاينة.'),
      ),
      Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F6F3),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline_rounded, color: shifaGreen, size: 20),
            SizedBox(width: 9),
            Expanded(
              child: Text(
                'تنبيه قرب نفاد الدواء غير مفعّل. يمكن حسابه مستقبلًا فقط عند توفر كمية ومعدل استهلاك موثوقين ومسجلين.',
                style: TextStyle(color: shifaMuted, height: 1.5, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
