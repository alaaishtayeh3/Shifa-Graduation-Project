import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/json_helpers.dart';
import '../../models/medicine.dart';
import '../../services/admin_api.dart';
import '../../services/api_client.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin/admin_ui.dart';
import '../../widgets/common_widgets.dart';
import 'admin_sections.dart';

/// The shared medicine catalog that every pharmacy sells from.
class AdminMedicinesPage extends StatefulWidget {
  const AdminMedicinesPage({super.key});

  @override
  State<AdminMedicinesPage> createState() => _AdminMedicinesPageState();
}

class _AdminMedicinesPageState extends State<AdminMedicinesPage> {
  int _version = 0;
  String _category = '';

  /// '', 'rx' (needs a prescription), 'otc' or 'unpriced'.
  String _kind = '';
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(
      text: takeRequestedSearch(AdminSection.medicines),
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _add(List<String> categories) async {
    final added = await showDialog<bool>(
      context: context,
      builder: (_) => _MedicineDialog(categories: categories),
    );
    if (added == true && mounted) {
      showMessage(
        context,
        context.tr('أُضيف الدواء إلى الكتالوج.', 'Added to the catalog.'),
      );
      setState(() => _version++);
    }
  }

  Future<void> _edit(Medicine medicine, List<String> categories) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _MedicineDialog(categories: categories, medicine: medicine),
    );
    if (saved == true && mounted) {
      showMessage(context, context.tr('حُفظت التعديلات.', 'Changes saved.'));
      setState(() => _version++);
    }
  }

  Future<void> _delete(Medicine medicine) async {
    final ok = await confirmAction(
      context,
      title: context.tr('حذف الدواء', 'Delete medicine'),
      message: context.tr(
        'حذف «${medicine.name} ${medicine.strength}» من الكتالوج ومن مخزون كل الصيدليات؟',
        'Delete "${medicine.name} ${medicine.strength}" from the catalog and every pharmacy\'s stock?',
      ),
      confirmLabel: context.tr('حذف', 'Delete'),
    );
    if (!ok || !mounted) return;
    try {
      await PlatformAdminApi.deleteMedicine(medicine.id);
      if (!mounted) return;
      showMessage(context, context.tr('حُذف الدواء.', 'Medicine deleted.'));
      setState(() => _version++);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  void _offers(Medicine medicine) => showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text('${medicine.name} · ${medicine.strength}'),
      content: SizedBox(
        width: 460,
        height: 340,
        child: SingleChildScrollView(
          child: AsyncSection<List<Map<String, dynamic>>>(
            load: () => ApiClient.fetchOfferRows(medicine.id),
            builder: (context, offers, _) {
              if (offers.isEmpty) {
                return Text(
                  context.tr(
                    'لا تبيعه أي صيدلية بعد.',
                    'No pharmacy sells it yet.',
                  ),
                );
              }
              return Column(
                children: [
                  for (final offer in offers)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(asString(offer['pharmacyName'])),
                      subtitle: Text(asString(offer['area'])),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            shekel(asDouble(offer['price'])),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            offer['available'] == true
                                ? context.tr('متوفر', 'In stock')
                                : context.tr('غير متوفر', 'Out of stock'),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: offer['available'] == true
                                  ? ShifaColors.success
                                  : ShifaColors.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialog).pop(),
          child: Text(context.tr('إغلاق', 'Close')),
        ),
      ],
    ),
  );

  Widget _menu(
    BuildContext context,
    Medicine medicine,
    List<String> categories,
  ) => PopupMenuButton<String>(
    tooltip: context.tr('إجراءات', 'Actions'),
    onSelected: (action) => switch (action) {
      'offers' => _offers(medicine),
      'edit' => _edit(medicine, categories),
      _ => _delete(medicine),
    },
    itemBuilder: (context) => [
      PopupMenuItem(
        value: 'offers',
        child: Text(context.tr('الأسعار بالصيدليات', 'Pharmacy prices')),
      ),
      PopupMenuItem(value: 'edit', child: Text(context.tr('تعديل', 'Edit'))),
      PopupMenuItem(value: 'delete', child: Text(context.tr('حذف', 'Delete'))),
    ],
  );

  @override
  Widget build(BuildContext context) => AsyncSection<List<Medicine>>(
    key: ValueKey('medicines$_version'),
    load: ApiClient.fetchMedicines,
    builder: (context, medicines, _) => _body(context, medicines),
  );

  Widget _body(BuildContext context, List<Medicine> all) {
    final query = searchKey(_search.text);
    final categories = {for (final m in all) m.category}.toList()..sort();
    final shown = all
        .where(
          (m) =>
              (_category.isEmpty || m.category == _category) &&
              switch (_kind) {
                'rx' => m.requiresPrescription,
                'otc' => !m.requiresPrescription,
                'unpriced' => m.offerCount == 0,
                _ => true,
              } &&
              (query.isEmpty ||
                  searchKey(m.name).contains(query) ||
                  searchKey(m.genericName).contains(query)),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminPageHeader(
          title: context.tr('كتالوج الأدوية', 'Medicine catalog'),
          subtitle: context.tr(
            'القائمة المشتركة التي تسعّر منها كل صيدلية مخزونها.',
            'The shared list each pharmacy prices its stock from.',
          ),
          actions: [
            ExportButton(
              fileName: 'shifa-medicines',
              headers: [
                'ID',
                context.tr('الاسم', 'Name'),
                context.tr('الاسم العلمي', 'Generic name'),
                context.tr('التركيز', 'Strength'),
                context.tr('التصنيف', 'Category'),
                context.tr('يحتاج وصفة', 'Prescription'),
                context.tr('عدد الصيدليات', 'Pharmacies'),
              ],
              rows: () => [
                for (final m in shown)
                  [
                    m.id,
                    m.name,
                    m.genericName,
                    m.strength,
                    m.category,
                    m.requiresPrescription
                        ? context.tr('نعم', 'Yes')
                        : context.tr('لا', 'No'),
                    m.offerCount,
                  ],
              ],
            ),
            FilledButton.icon(
              onPressed: () => _add(categories),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(context.tr('دواء جديد', 'New medicine')),
            ),
          ],
        ),
        AdminTileGrid(
          children: [
            StatTile(
              label: context.tr('كل الأدوية', 'All medicines'),
              value: '${all.length}',
              icon: Icons.medication_outlined,
              onTap: () => setState(() => _kind = ''),
            ),
            StatTile(
              label: context.tr('تحتاج وصفة', 'Need a prescription'),
              value: '${all.where((m) => m.requiresPrescription).length}',
              icon: Icons.description_outlined,
              color: ShifaColors.info,
              onTap: () => setState(() => _kind = 'rx'),
            ),
            StatTile(
              label: context.tr('بلا أي سعر', 'Without any price'),
              value: '${all.where((m) => m.offerCount == 0).length}',
              icon: Icons.money_off_rounded,
              color: ShifaColors.warning,
              onTap: () => setState(() => _kind = 'unpriced'),
            ),
            StatTile(
              label: context.tr('التصنيفات', 'Categories'),
              value: '${categories.length}',
              icon: Icons.category_outlined,
            ),
          ],
        ),
        AdminSearchField(
          controller: _search,
          hint: context.tr(
            'ابحث بالاسم التجاري أو العلمي',
            'Search by brand or generic name',
          ),
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        Wrap(
          spacing: ShifaSpacing.md,
          runSpacing: ShifaSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilterChips<String>(
              options: {
                '': context.tr('الكل', 'All'),
                'rx': context.tr('بوصفة', 'Prescription'),
                'otc': context.tr('بدون وصفة', 'Over the counter'),
                'unpriced': context.tr('غير مسعّر', 'Unpriced'),
              },
              selected: _kind,
              onSelected: (value) => setState(() => _kind = value),
            ),
            if (categories.length > 1)
              DropdownButton<String>(
                value: categories.contains(_category) ? _category : '',
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(context.tr('كل التصنيفات', 'All categories')),
                  ),
                  for (final category in categories)
                    DropdownMenuItem(value: category, child: Text(category)),
                ],
                onChanged: (value) => setState(() => _category = value ?? ''),
              ),
          ],
        ),
        const SizedBox(height: ShifaSpacing.sm),
        if (shown.isEmpty)
          EmptyState(
            icon: Icons.medication_outlined,
            title: all.isEmpty
                ? context.tr('الكتالوج فارغ.', 'The catalog is empty.')
                : context.tr('لا توجد أدوية مطابقة.', 'No matches.'),
          )
        else
          AdminTable<Medicine>(
            key: ValueKey('$_category|$_kind|$query'),
            rows: shown,
            onTap: _offers,
            columns: [
              AdminColumn(
                context.tr('الدواء', 'Medicine'),
                flex: 4,
                sortBy: (m) => searchKey(m.name),
                cell: (context, m) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${m.genericName} · ${m.strength}',
                      style: TextStyle(
                        color: ShifaColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              AdminColumn(
                context.tr('التصنيف', 'Category'),
                sortBy: (m) => searchKey(m.category),
                cell: (context, m) =>
                    Text(m.category, style: const TextStyle(fontSize: 12.5)),
              ),
              AdminColumn(
                context.tr('الوصفة', 'Prescription'),
                cell: (context, m) => Pill(
                  label: m.requiresPrescription
                      ? context.tr('مطلوبة', 'Required')
                      : context.tr('غير مطلوبة', 'Not needed'),
                  color: m.requiresPrescription
                      ? ShifaColors.info
                      : ShifaColors.textSecondary,
                ),
              ),
              AdminColumn(
                context.tr('الصيدليات', 'Sold by'),
                sortBy: (m) => m.offerCount,
                cell: (context, m) => Text('${m.offerCount}'),
              ),
              AdminColumn(
                '',
                flex: 1,
                cell: (context, m) => _menu(context, m, categories),
              ),
            ],
          ),
      ],
    );
  }
}

/// Adds a medicine to the catalog, or changes [medicine].
class _MedicineDialog extends StatefulWidget {
  const _MedicineDialog({required this.categories, this.medicine});

  final List<String> categories;
  final Medicine? medicine;

  @override
  State<_MedicineDialog> createState() => _MedicineDialogState();
}

class _MedicineDialogState extends State<_MedicineDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.medicine?.name);
  late final _generic = TextEditingController(
    text: widget.medicine?.genericName,
  );
  late final _strength = TextEditingController(text: widget.medicine?.strength);
  late final _category = TextEditingController(text: widget.medicine?.category);
  late bool _prescription = widget.medicine?.requiresPrescription ?? false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _generic.dispose();
    _strength.dispose();
    _category.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final medicine = widget.medicine;
      if (medicine == null) {
        await PharmacyAdminApi.addToCatalog(
          name: _name.text.trim(),
          genericName: _generic.text.trim(),
          strength: _strength.text.trim(),
          category: _category.text.trim(),
          requiresPrescription: _prescription,
        );
      } else {
        await PlatformAdminApi.updateMedicine(
          medicine.id,
          name: _name.text.trim(),
          genericName: _generic.text.trim(),
          strength: _strength.text.trim(),
          category: _category.text.trim(),
          requiresPrescription: _prescription,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showError(context, error);
      }
    }
  }

  Widget _field(TextEditingController controller, String label) => Padding(
    padding: const EdgeInsets.only(bottom: ShifaSpacing.sm),
    child: TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      validator: (value) => (value ?? '').trim().isEmpty
          ? context.tr('هذا الحقل مطلوب.', 'This field is required.')
          : null,
    ),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.medicine == null
          ? context.tr('دواء جديد', 'New medicine')
          : context.tr('تعديل الدواء', 'Edit medicine'),
    ),
    content: SizedBox(
      width: 440,
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(_name, context.tr('الاسم التجاري', 'Brand name')),
              _field(_generic, context.tr('الاسم العلمي', 'Generic name')),
              _field(_strength, context.tr('التركيز', 'Strength')),
              _field(_category, context.tr('التصنيف', 'Category')),
              if (widget.categories.isNotEmpty)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Wrap(
                    spacing: 6,
                    children: [
                      for (final category in widget.categories.take(6))
                        ActionChip(
                          label: Text(category),
                          onPressed: () => _category.text = category,
                        ),
                    ],
                  ),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  context.tr('يحتاج وصفة طبية', 'Needs a prescription'),
                ),
                value: _prescription,
                onChanged: (value) => setState(() => _prescription = value),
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
        onPressed: _saving ? null : _save,
        child: Text(
          widget.medicine == null
              ? context.tr('إضافة', 'Add')
              : context.tr('حفظ', 'Save'),
        ),
      ),
    ],
  );
}
