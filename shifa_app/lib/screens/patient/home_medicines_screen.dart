import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/home_medicine.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/form_dialog.dart';
import '../../widgets/navigation/patient_shell.dart';
import '../../models/json_helpers.dart';

Color _statusColor(ExpiryStatus status) => switch (status) {
  ExpiryStatus.expired => ShifaColors.error,
  ExpiryStatus.soon => ShifaColors.warning,
  ExpiryStatus.ok => ShifaColors.success,
};

String _statusText(BuildContext context, HomeMedicine item) {
  final days = item.daysLeft;
  return switch (item.status) {
    ExpiryStatus.expired => context.tr(
      days == -1 ? 'منتهي منذ يوم' : 'منتهي منذ ${-days} يوم',
      days == -1 ? 'Expired 1 day ago' : 'Expired ${-days} days ago',
    ),
    ExpiryStatus.soon => days == 0
        ? context.tr('تنتهي صلاحيته اليوم', 'Expires today')
        : context.tr('تنتهي بعد $days يوم', 'Expires in $days days'),
    ExpiryStatus.ok => context.tr('ساري', 'Valid'),
  };
}

/// The medicines kept at home, with how long each one stays good.
class HomeMedicinesScreen extends StatefulWidget {
  const HomeMedicinesScreen({super.key});

  @override
  State<HomeMedicinesScreen> createState() => _HomeMedicinesScreenState();
}

class _HomeMedicinesScreenState extends State<HomeMedicinesScreen> {
  int _version = 0;

  void _refresh() => setState(() => _version++);

  Future<void> _edit([HomeMedicine? item]) async {
    final editing = item != null;
    final saved = await showFormDialog(
      context,
      title: editing
          ? context.tr('تعديل الدواء', 'Edit medicine')
          : context.tr('إضافة دواء إلى الصندوق', 'Add a medicine to the box'),
      submitLabel: editing ? context.tr('حفظ', 'Save') : context.tr('إضافة', 'Add'),
      fields: [
        FieldSpec('name', context.tr('اسم الدواء', 'Medicine name'), initial: item?.name ?? '', maxLength: 160),
        FieldSpec(
          'expiryDate',
          context.tr('تاريخ الانتهاء (YYYY-MM-DD)', 'Expiry date (YYYY-MM-DD)'),
          initial: item?.expiryDate ?? '',
          keyboard: TextInputType.datetime,
          leftToRight: true,
          validator: (value) {
            final date = DateTime.tryParse(value);
            if (date == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
              return context.tr('اكتب التاريخ هكذا: 2027-01-31', 'Write the date like 2027-01-31');
            }
            return null;
          },
        ),
        FieldSpec('strength', context.tr('التركيز (اختياري)', 'Strength (optional)'), initial: item?.strength ?? '', required: false, maxLength: 100),
        FieldSpec('quantity', context.tr('الكمية (اختياري)', 'Quantity (optional)'), initial: item?.quantity ?? '', required: false, maxLength: 60),
        FieldSpec('notes', context.tr('ملاحظات (اختياري)', 'Notes (optional)'), initial: item?.notes ?? '', required: false, maxLength: 255),
      ],
      onSubmit: (values) async {
        String? optional(String key) => values[key]!.isEmpty ? null : values[key];
        if (editing) {
          await HomeMedicinesApi.update(
            item.id,
            name: values['name']!,
            expiryDate: values['expiryDate']!,
            strength: optional('strength'),
            quantity: optional('quantity'),
            notes: optional('notes'),
          );
        } else {
          await HomeMedicinesApi.create(
            name: values['name']!,
            expiryDate: values['expiryDate']!,
            strength: optional('strength'),
            quantity: optional('quantity'),
            notes: optional('notes'),
          );
        }
      },
    );
    if (saved && mounted) _refresh();
  }

  Future<void> _remove(HomeMedicine item) async {
    final sure = await confirmAction(
      context,
      title: context.tr('إزالة الدواء', 'Remove the medicine'),
      message: context.tr('إزالة «${item.name}» من الصندوق؟', 'Remove "${item.name}" from the box?'),
      confirmLabel: context.tr('إزالة', 'Remove'),
    );
    if (!sure || !mounted) return;
    try {
      await HomeMedicinesApi.delete(item.id);
      if (mounted) _refresh();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('صندوق أدويتي', 'My medicine box'),
    selectedIndex: 16,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('صندوق أدويتي', 'My medicine box'),
          subtitle: context.tr(
            'سجّل الأدوية الموجودة في بيتك وتواريخ انتهائها، لننبّهك قبل أن تنتهي صلاحيتها.',
            'Record the medicines you keep at home and their expiry dates, and we will warn you before they expire.',
          ),
          trailing: FilledButton.icon(
            onPressed: _edit,
            icon: const Icon(Icons.add_rounded),
            label: Text(context.tr('إضافة دواء', 'Add a medicine')),
          ),
        ),
        AuthGate(
          builder: (context) => AsyncSection<HomeMedicineBox>(
            key: ValueKey('box$_version'),
            load: HomeMedicinesApi.list,
            builder: (context, box, _) {
              if (box.items.isEmpty) {
                return EmptyState(
                  icon: Icons.medical_services_outlined,
                  title: context.tr('الصندوق فارغ', 'The box is empty'),
                  message: context.tr(
                    'أضف أدوية بيتك مع تاريخ انتهاء كل دواء، وسننبّهك قبل انتهائه.',
                    'Add your home medicines with each expiry date and we will warn you before they expire.',
                  ),
                  actionLabel: context.tr('إضافة دواء', 'Add a medicine'),
                  onAction: _edit,
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (box.expired > 0 || box.soon > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: ShifaSpacing.sm),
                      child: Wrap(
                        spacing: ShifaSpacing.xs,
                        runSpacing: ShifaSpacing.xs,
                        children: [
                          if (box.expired > 0)
                            StatusChip(
                              label: context.tr('${box.expired} منتهية الصلاحية', '${box.expired} expired'),
                              color: ShifaColors.error,
                            ),
                          if (box.soon > 0)
                            StatusChip(
                              label: context.tr('${box.soon} تنتهي قريبًا', '${box.soon} expiring soon'),
                              color: ShifaColors.warning,
                            ),
                        ],
                      ),
                    ),
                  CardGrid(
                    minWidth: 340,
                    children: [
                      for (final item in box.items)
                        _MedicineCard(
                          item: item,
                          onEdit: () => _edit(item),
                          onRemove: () => _remove(item),
                          onDonate: () => Navigator.of(context).pushNamed(
                            AppRoutes.patientMedicineDonation,
                            arguments: item,
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _MedicineCard extends StatelessWidget {
  const _MedicineCard({
    required this.item,
    required this.onEdit,
    required this.onRemove,
    required this.onDonate,
  });

  final HomeMedicine item;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  final VoidCallback onDonate;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(item.status);
    final details = [
      if (item.strength != null) item.strength!,
      if (item.quantity != null) item.quantity!,
    ].join(' · ');
    return SectionCard(
      borderColor: item.status == ExpiryStatus.ok ? null : color.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.medication_outlined, color: color),
              ),
              const SizedBox(width: ShifaSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: ShifaColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    if (details.isNotEmpty)
                      Text(details, style: TextStyle(color: ShifaColors.textSecondary, fontSize: 13)),
                  ],
                ),
              ),
              IconButton(
                tooltip: context.tr('تعديل', 'Edit'),
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
              IconButton(
                tooltip: context.tr('إزالة', 'Remove'),
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: ShifaSpacing.sm),
          Wrap(
            spacing: ShifaSpacing.xs,
            runSpacing: ShifaSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusChip(label: _statusText(context, item), color: color),
              Text(
                '${context.tr('ينتهي', 'Expires')}: ${ltr(item.expiryDate)}',
                style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12.5),
              ),
            ],
          ),
          if (item.notes != null) ...[
            const SizedBox(height: ShifaSpacing.xs),
            Text(item.notes!, style: TextStyle(color: ShifaColors.textSecondary, fontSize: 13)),
          ],
          if (item.status == ExpiryStatus.expired) ...[
            const SizedBox(height: ShifaSpacing.xs),
            Text(
              context.tr(
                'لا تستعمله ولا تتبرع به. اسأل الصيدلي عن التخلص الآمن منه.',
                'Do not use or donate it. Ask a pharmacist how to dispose of it safely.',
              ),
              style: TextStyle(color: ShifaColors.error, fontSize: 12.5, height: 1.5),
            ),
          ] else if (item.donatable) ...[
            const SizedBox(height: ShifaSpacing.xs),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: onDonate,
                icon: const Icon(Icons.volunteer_activism_outlined, size: 18),
                label: Text(context.tr('تبرّع به', 'Donate it')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
