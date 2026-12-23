import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/json_helpers.dart';
import '../../models/vaccination.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/form_dialog.dart';
import '../../widgets/navigation/patient_shell.dart';

/// "3 months", "1 year 2 months" ... for a child born on [birth], as of [now].
String ageText(BuildContext context, DateTime birth, DateTime now) {
  var months = (now.year - birth.year) * 12 + now.month - birth.month;
  if (now.day < birth.day) months--;
  if (months < 1) {
    final days = now.difference(birth).inDays.clamp(0, 31);
    return context.tr(
      days == 1 ? 'يوم واحد' : '$days أيام',
      days == 1 ? '1 day' : '$days days',
    );
  }
  if (months < 24) {
    return context.tr(
      months == 1
          ? 'شهر واحد'
          : months == 2
          ? 'شهران'
          : months <= 10
          ? '$months أشهر'
          : '$months شهرًا',
      months == 1 ? '1 month' : '$months months',
    );
  }
  final years = months ~/ 12;
  final rest = months % 12;
  final yearsAr = years == 2
      ? 'سنتان'
      : (years <= 10 ? '$years سنوات' : '$years سنة');
  return context.tr(
    rest == 0 ? yearsAr : '$yearsAr و$rest شهرًا',
    rest == 0 ? '$years years' : '$years years $rest months',
  );
}

Color _statusColor(DoseStatus status) => switch (status) {
  DoseStatus.done => ShifaColors.success,
  DoseStatus.overdue => ShifaColors.error,
  DoseStatus.due => ShifaColors.warning,
  DoseStatus.upcoming => ShifaColors.info,
};

String _statusLabel(BuildContext context, DoseStatus status) =>
    switch (status) {
      DoseStatus.done => context.tr('تم', 'Given'),
      DoseStatus.overdue => context.tr('متأخرة', 'Overdue'),
      DoseStatus.due => context.tr('مستحقة الآن', 'Due now'),
      DoseStatus.upcoming => context.tr('قادمة', 'Upcoming'),
    };

/// The children of the signed-in user, each with how far along their vaccinations are.
class VaccinationsScreen extends StatefulWidget {
  const VaccinationsScreen({super.key});

  @override
  State<VaccinationsScreen> createState() => _VaccinationsScreenState();
}

class _VaccinationsScreenState extends State<VaccinationsScreen> {
  int _version = 0;

  void _refresh() => setState(() => _version++);

  Future<void> _add() async {
    String? sex;
    final added = await showFormDialog(
      context,
      title: context.tr('إضافة طفل', 'Add a child'),
      submitLabel: context.tr('إضافة', 'Add'),
      fields: [
        FieldSpec(
          'name',
          context.tr('اسم الطفل', "Child's name"),
          maxLength: 100,
        ),
        FieldSpec(
          'birthDate',
          context.tr(
            'تاريخ الميلاد (YYYY-MM-DD)',
            'Date of birth (YYYY-MM-DD)',
          ),
          keyboard: TextInputType.datetime,
          leftToRight: true,
          validator: (value) {
            final date = DateTime.tryParse(value);
            if (date == null ||
                !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
              return context.tr(
                'اكتب التاريخ هكذا: 2026-01-31',
                'Write the date like 2026-01-31',
              );
            }
            if (date.isAfter(DateTime.now())) {
              return context.tr(
                'تاريخ الميلاد لا يمكن أن يكون في المستقبل',
                'The date cannot be in the future',
              );
            }
            return null;
          },
        ),
      ],
      extra: (context, refresh) => [
        Wrap(
          spacing: ShifaSpacing.xs,
          children: [
            for (final (value, ar, en) in const [
              ('female', 'أنثى', 'Girl'),
              ('male', 'ذكر', 'Boy'),
            ])
              ChoiceChip(
                label: Text(context.tr(ar, en)),
                selected: sex == value,
                onSelected: (picked) {
                  sex = picked ? value : null;
                  refresh();
                },
              ),
          ],
        ),
      ],
      onSubmit: (values) async {
        await ChildrenApi.create(
          name: values['name']!,
          birthDate: values['birthDate']!,
          sex: sex,
        );
      },
    );
    if (added && mounted) _refresh();
  }

  Future<void> _open(Child child) async {
    await Navigator.of(context)
        .pushNamed(AppRoutes.patientVaccinationPlan, arguments: child);
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('تطعيمات الأطفال', 'Child vaccinations'),
    selectedIndex: 14,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('تطعيمات الأطفال', 'Child vaccinations'),
          subtitle: context.tr(
            'أضف أطفالك لتتابع جدول تطعيماتهم، وتعرف ما هو مستحق وما فات موعده.',
            "Add your children to follow their vaccination schedule and see what is due or late.",
          ),
          trailing: FilledButton.icon(
            onPressed: _add,
            icon: const Icon(Icons.child_care_rounded),
            label: Text(context.tr('إضافة طفل', 'Add a child')),
          ),
        ),
        AuthGate(
          builder: (context) => AsyncSection<List<Child>>(
            key: ValueKey('children$_version'),
            load: ChildrenApi.list,
            builder: (context, children, _) {
              if (children.isEmpty) {
                return EmptyState(
                  icon: Icons.vaccines_rounded,
                  title: context.tr(
                    'لم تضف أي طفل بعد',
                    'No children added yet',
                  ),
                  message: context.tr(
                    'أضف طفلك وتاريخ ميلاده، وسنعرض لك جدول التطعيمات مع مواعيدها.',
                    "Add your child and their date of birth, and we'll show the vaccination schedule with its dates.",
                  ),
                  actionLabel: context.tr('إضافة طفل', 'Add a child'),
                  onAction: _add,
                );
              }
              return CardGrid(
                minWidth: 360,
                children: [
                  for (final child in children)
                    _ChildCard(child: child, onTap: () => _open(child)),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _ChildCard extends StatelessWidget {
  const _ChildCard({required this.child, required this.onTap});

  final Child child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final summary = child.summary;
    final next = summary.next;
    final birth = child.birth;
    return SectionCard(
      onTap: onTap,
      margin: const EdgeInsets.only(bottom: ShifaSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: ShifaColors.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  child.sex == 'male'
                      ? Icons.boy_rounded
                      : child.sex == 'female'
                      ? Icons.girl_rounded
                      : Icons.child_care_rounded,
                  color: ShifaColors.primary,
                ),
              ),
              const SizedBox(width: ShifaSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ShifaColors.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (birth != null)
                      Text(
                        ageText(context, birth, DateTime.now()),
                        style: TextStyle(
                          color: ShifaColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
                color: ShifaColors.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: ShifaSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(ShifaRadii.pill),
            child: LinearProgressIndicator(
              value: summary.progress,
              minHeight: 8,
              backgroundColor: ShifaColors.border,
            ),
          ),
          const SizedBox(height: ShifaSpacing.xs),
          Text(
            context.tr(
              'أُعطي ${summary.done} من ${summary.total} جرعة',
              '${summary.done} of ${summary.total} doses given',
            ),
            style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: ShifaSpacing.sm),
          Wrap(
            spacing: ShifaSpacing.xs,
            runSpacing: ShifaSpacing.xs,
            children: [
              if (summary.overdue > 0)
                StatusChip(
                  label: context.tr(
                    '${summary.overdue} متأخرة',
                    '${summary.overdue} overdue',
                  ),
                  color: ShifaColors.error,
                ),
              if (next != null)
                StatusChip(
                  label:
                      '${next.vaccine.pick(context.isArabic)} · ${ltr(next.dueDate)}',
                  color: _statusColor(next.status),
                )
              else
                StatusChip(
                  label: context.tr('اكتملت كل الجرعات', 'All doses given'),
                  color: ShifaColors.success,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One child's whole schedule, grouped by age.
class VaccinationPlanScreen extends StatefulWidget {
  const VaccinationPlanScreen({super.key, required this.child});

  final Child child;

  @override
  State<VaccinationPlanScreen> createState() => _VaccinationPlanScreenState();
}

class _VaccinationPlanScreenState extends State<VaccinationPlanScreen> {
  int _version = 0;

  void _refresh() => setState(() => _version++);

  Future<void> _markGiven(VaccineDose dose) async {
    final birth = widget.child.birth ?? DateTime(2000);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: today,
      firstDate: birth,
      lastDate: today,
      helpText: context.tr('متى أُعطيت الجرعة؟', 'When was the dose given?'),
    );
    if (picked == null || !mounted) return;
    try {
      await ChildrenApi.markGiven(
        widget.child.id,
        dose.code,
        givenOn: apiDate(picked),
      );
      if (mounted) _refresh();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _undo(VaccineDose dose) async {
    try {
      await ChildrenApi.unmark(widget.child.id, dose.code);
      if (mounted) _refresh();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _remove() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('حذف الطفل', 'Remove child')),
        content: Text(
          context.tr(
            'سيُحذف ${widget.child.name} مع سجل تطعيماته. لا يمكن التراجع.',
            "${widget.child.name} and the vaccination record will be deleted. This can't be undone.",
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.tr('إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.tr('حذف', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ChildrenApi.delete(widget.child.id);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  String _groupTitle(BuildContext context, int months) {
    if (months == 0) return context.tr('عند الولادة', 'At birth');
    if (months == 12) return context.tr('عمر سنة', 'At 1 year');
    if (months == 18) return context.tr('عمر سنة ونصف', 'At 18 months');
    if (months % 12 == 0) {
      final years = months ~/ 12;
      return context.tr('عمر $years سنوات', 'At $years years');
    }
    return context.tr(
      months == 2
          ? 'عمر شهرين'
          : (months <= 10 ? 'عمر $months أشهر' : 'عمر $months شهرًا'),
      'At $months months',
    );
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: widget.child.name,
    selectedIndex: 14,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: widget.child.name,
          subtitle: widget.child.birth == null
              ? null
              : '${context.tr('العمر', 'Age')}: ${ageText(context, widget.child.birth!, DateTime.now())}',
          trailing: OutlinedButton.icon(
            onPressed: _remove,
            icon: const Icon(Icons.delete_outline_rounded),
            label: Text(context.tr('حذف الطفل', 'Remove child')),
          ),
        ),
        AsyncSection<VaccinationPlan>(
          key: ValueKey('plan$_version'),
          load: () => ChildrenApi.plan(widget.child.id),
          builder: (context, plan, _) {
            final groups = <int, List<VaccineDose>>{};
            for (final dose in plan.doses) {
              groups.putIfAbsent(dose.dueMonths, () => []).add(dose);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(
                          'أُعطي ${plan.summary.done} من ${plan.summary.total} جرعة',
                          '${plan.summary.done} of ${plan.summary.total} doses given',
                        ),
                        style: TextStyle(
                          color: ShifaColors.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: ShifaSpacing.sm),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(ShifaRadii.pill),
                        child: LinearProgressIndicator(
                          value: plan.summary.progress,
                          minHeight: 10,
                          backgroundColor: ShifaColors.border,
                        ),
                      ),
                      if (plan.summary.overdue > 0) ...[
                        const SizedBox(height: ShifaSpacing.sm),
                        StatusChip(
                          label: context.tr(
                            '${plan.summary.overdue} جرعة متأخرة',
                            '${plan.summary.overdue} doses overdue',
                          ),
                          color: ShifaColors.error,
                        ),
                      ],
                    ],
                  ),
                ),
                _AssistantCard(
                  name: widget.child.name,
                  onOpen: () => Navigator.of(context).pushNamed(
                    AppRoutes.patientVaccineAssistant,
                    arguments: (widget.child, plan.official),
                  ),
                ),
                if (!plan.official)
                  SectionCard(
                    color: ShifaColors.warningContainer,
                    borderColor: ShifaColors.warning.withValues(alpha: 0.3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          color: ShifaColors.warning,
                          size: 20,
                        ),
                        const SizedBox(width: ShifaSpacing.sm),
                        Expanded(
                          child: Text(
                            plan.source.pick(context.isArabic),
                            style: TextStyle(
                              color: ShifaColors.warning,
                              fontSize: 12.5,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                for (final entry in groups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(
                      top: ShifaSpacing.sm,
                      bottom: ShifaSpacing.xs,
                    ),
                    child: Text(
                      _groupTitle(context, entry.key),
                      style: TextStyle(
                        color: ShifaColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  for (final dose in entry.value)
                    _DoseTile(
                      dose: dose,
                      onGive: () => _markGiven(dose),
                      onUndo: () => _undo(dose),
                    ),
                ],
              ],
            );
          },
        ),
      ],
    ),
  );
}

/// Opens the vaccine assistant for this child.
class _AssistantCard extends StatelessWidget {
  const _AssistantCard({required this.name, required this.onOpen});

  final String name;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => SectionCard(
    onTap: onOpen,
    child: Row(
      children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: shifaGreen.withValues(alpha: 0.12),
          child: Icon(Icons.support_agent_rounded, color: shifaGreen),
        ),
        const SizedBox(width: ShifaSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('اسأل مساعد التطعيمات', 'Ask the vaccine assistant'),
                style: TextStyle(
                  color: ShifaColors.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                context.tr(
                  'عن الجرعة القادمة لـ$name، أو الأعراض بعد اللقاح، أو موعد فاتكم.',
                  "About $name's next dose, reactions after a vaccine, or a missed date.",
                ),
                style: TextStyle(
                  color: ShifaColors.textSecondary,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: ShifaSpacing.xs),
        Icon(
          context.isArabic
              ? Icons.chevron_left_rounded
              : Icons.chevron_right_rounded,
          color: shifaGreen,
        ),
      ],
    ),
  );
}

class _DoseTile extends StatelessWidget {
  const _DoseTile({
    required this.dose,
    required this.onGive,
    required this.onUndo,
  });

  final VaccineDose dose;
  final VoidCallback onGive;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(dose.status);
    final done = dose.status == DoseStatus.done;
    return SectionCard(
      margin: const EdgeInsets.only(bottom: ShifaSpacing.xs),
      padding: const EdgeInsets.symmetric(
        horizontal: ShifaSpacing.md,
        vertical: ShifaSpacing.sm,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              done ? Icons.check_rounded : Icons.vaccines_rounded,
              color: color,
              size: 22,
            ),
          ),
          const SizedBox(width: ShifaSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dose.vaccine.pick(context.isArabic),
                  style: TextStyle(
                    color: ShifaColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${dose.dose.pick(context.isArabic)} · ${done ? '${context.tr('أُعطيت في', 'Given on')} ${ltr('${dose.givenOn}')}' : '${context.tr('الموعد', 'Due')} ${ltr(dose.dueDate)}'}',
                  style: TextStyle(
                    color: ShifaColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: ShifaSpacing.xs),
                Wrap(
                  spacing: ShifaSpacing.xs,
                  runSpacing: ShifaSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusChip(
                      label: _statusLabel(context, dose.status),
                      color: color,
                    ),
                    if (done)
                      TextButton(
                        onPressed: onUndo,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 32),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        child: Text(context.tr('تراجع', 'Undo')),
                      )
                    else
                      FilledButton.tonal(
                        onPressed: onGive,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 32),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: Text(context.tr('تم إعطاؤها', 'Mark as given')),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
