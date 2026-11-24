import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/admin_models.dart';
import '../../models/json_helpers.dart';
import '../../models/medicine.dart';
import '../../services/admin_api.dart';
import '../../services/api_client.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';

/// The pharmacy's stock: price, quantity, expiry and availability of each medicine.
class PharmacyStockTab extends StatefulWidget {
  const PharmacyStockTab({super.key});

  @override
  State<PharmacyStockTab> createState() => _PharmacyStockTabState();
}

class _PharmacyStockTabState extends State<PharmacyStockTab> {
  final _search = TextEditingController();
  int _version = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() => setState(() => _version++);

  Future<void> _edit({InventoryItem? item}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: _StockDialog(existing: item),
        ),
      ),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _toggle(InventoryItem item, bool available) async {
    try {
      await PharmacyAdminApi.saveStock(
        item.medicineId,
        price: item.price,
        available: available,
      );
      if (mounted) _reload();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _remove(InventoryItem item) async {
    final ok = await confirmAction(
      context,
      title: context.tr('إزالة من المخزون', 'Remove from stock'),
      message: context.tr(
        'إزالة ${item.name} من مخزون الصيدلية؟',
        'Remove ${item.name} from the pharmacy stock?',
      ),
      confirmLabel: context.tr('إزالة', 'Remove'),
    );
    if (!ok || !mounted) return;
    try {
      await PharmacyAdminApi.removeStock(item.medicineId);
      if (mounted) _reload();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Color _expiryColor(String? date) {
    if (date == null) return shifaMuted;
    final days = DateTime.tryParse(date)?.difference(DateTime.now()).inDays;
    if (days == null) return shifaMuted;
    if (days < 0) return const Color(0xFFB3463A);
    if (days <= 30) return const Color(0xFF9B5727);
    return shifaMuted;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PageHeading(
        title: context.tr('المخزون والأسعار', 'Stock and prices'),
        subtitle: context.tr(
          'الأسعار والتوفر تظهر للمرضى فورًا. سجّل الكمية وتاريخ الانتهاء لتصلك التنبيهات.',
          'Prices and availability are shown to patients at once. Set a quantity and expiry date to get alerts.',
        ),
        trailing: FilledButton.icon(
          onPressed: () => _edit(),
          icon: const Icon(Icons.add_rounded),
          label: Text(context.tr('إضافة دواء', 'Add medicine')),
        ),
      ),
      TextField(
        controller: _search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: context.tr('ابحث في المخزون', 'Search the stock'),
          border: const OutlineInputBorder(),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
      const SizedBox(height: ShifaSpacing.md),
      AsyncSection<List<InventoryItem>>(
        key: ValueKey('stock$_version'),
        load: PharmacyAdminApi.inventory,
        builder: (context, items, _) {
          final query = _search.text.trim().toLowerCase();
          final shown = items
              .where(
                (i) =>
                    query.isEmpty ||
                    i.name.toLowerCase().contains(query) ||
                    i.genericName.toLowerCase().contains(query),
              )
              .toList();
          if (items.isEmpty) {
            return EmptyState(
              icon: Icons.inventory_2_outlined,
              title: context.tr(
                'مخزون الصيدلية فارغ.',
                'Your pharmacy stock is empty.',
              ),
              message: context.tr(
                'أضف دواءً ليظهر للمرضى.',
                'Add a medicine to make it available to patients.',
              ),
              actionLabel: context.tr('إضافة دواء', 'Add medicine'),
              onAction: () => _edit(),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final item in shown)
                SectionCard(
                  margin: const EdgeInsetsDirectional.only(
                    bottom: ShifaSpacing.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: ShifaSpacing.sm,
                        runSpacing: ShifaSpacing.xs,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 360),
                            child: Text(
                              '${item.name} · ${item.strength}',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: ShifaColors.textPrimary,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ),
                          Text(
                            shekel(item.price),
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: ShifaColors.primaryDark,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: ShifaSpacing.md,
                        runSpacing: 2,
                        children: [
                          Text(
                            item.quantity == null
                                ? context.tr(
                                    'الكمية: غير محسوبة',
                                    'Quantity: not counted',
                                  )
                                : context.tr(
                                    'الكمية: ${item.quantity}',
                                    'Quantity: ${item.quantity}',
                                  ),
                            style: TextStyle(
                              color:
                                  item.quantity != null &&
                                      item.quantity! <= item.lowStockThreshold
                                  ? ShifaColors.warning
                                  : ShifaColors.textSecondary,
                            ),
                          ),
                          Text(
                            item.expiryDate == null
                                ? context.tr(
                                    'الانتهاء: غير مسجّل',
                                    'Expiry: not set',
                                  )
                                : context.tr(
                                    'الانتهاء: ${item.expiryDate}',
                                    'Expires: ${item.expiryDate}',
                                  ),
                            style: TextStyle(
                              color: _expiryColor(item.expiryDate),
                            ),
                          ),
                        ],
                      ),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: ShifaSpacing.sm,
                        runSpacing: ShifaSpacing.xs,
                        children: [
                          Switch(
                            value: item.available,
                            onChanged: (value) => _toggle(item, value),
                          ),
                          Text(
                            item.available
                                ? context.tr('متوفر', 'Available')
                                : context.tr('غير متوفر', 'Unavailable'),
                          ),
                          IconButton(
                            tooltip: context.tr('تعديل', 'Edit'),
                            onPressed: () => _edit(item: item),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: context.tr('إزالة', 'Remove'),
                            onPressed: () => _remove(item),
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              if (shown.isEmpty)
                EmptyState(
                  icon: Icons.search_off_rounded,
                  title: context.tr(
                    'لا توجد أدوية مطابقة.',
                    'No matching medicines.',
                  ),
                  message: context.tr(
                    'جرّب اسمًا آخر أو امسح البحث.',
                    'Try another name or clear the search.',
                  ),
                  actionLabel: context.tr('مسح البحث', 'Clear search'),
                  onAction: () {
                    _search.clear();
                    setState(() {});
                  },
                ),
            ],
          );
        },
      ),
    ],
  );
}

/// Adds a medicine to the stock (existing == null) or edits one.
class _StockDialog extends StatefulWidget {
  const _StockDialog({this.existing});

  final InventoryItem? existing;

  @override
  State<_StockDialog> createState() => _StockDialogState();
}

class _StockDialogState extends State<_StockDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _price;
  late final TextEditingController _quantity;
  late final TextEditingController _threshold;
  // New catalog medicine
  final _newName = TextEditingController();
  final _newGeneric = TextEditingController();
  final _newStrength = TextEditingController();
  final _newCategory = TextEditingController();
  bool _newRx = false;
  bool _createNew = false;

  Medicine? _picked;
  late bool _available;
  DateTime? _expiry;
  bool _saving = false;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _price = TextEditingController(
      text: e == null ? '' : e.price.toStringAsFixed(2),
    );
    _quantity = TextEditingController(text: e?.quantity?.toString() ?? '');
    _threshold = TextEditingController(text: '${e?.lowStockThreshold ?? 5}');
    _available = e?.available ?? true;
    _expiry = e?.expiryDate == null ? null : DateTime.tryParse(e!.expiryDate!);
  }

  @override
  void dispose() {
    for (final c in [
      _price,
      _quantity,
      _threshold,
      _newName,
      _newGeneric,
      _newStrength,
      _newCategory,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiry ?? now.add(const Duration(days: 365)),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) setState(() => _expiry = picked);
  }

  Future<void> _save() async {
    if (_formKey.currentState?.validate() != true || _saving) return;
    if (!_editing && !_createNew && _picked == null) {
      showMessage(
        context,
        context.tr(
          'اختر دواءً من الكتالوج أو أضف دواءً جديدًا.',
          'Pick a medicine from the catalog or add a new one.',
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      var medicineId =
          widget.existing?.medicineId ?? int.tryParse(_picked?.id ?? '');
      if (!_editing && _createNew) {
        final created = await PharmacyAdminApi.addToCatalog(
          name: _newName.text.trim(),
          genericName: _newGeneric.text.trim(),
          strength: _newStrength.text.trim(),
          category: _newCategory.text.trim(),
          requiresPrescription: _newRx,
        );
        medicineId = int.parse(created.id);
      }
      final quantityText = _quantity.text.trim();
      final hadQuantity = widget.existing?.quantity != null;
      await PharmacyAdminApi.saveStock(
        medicineId!,
        price: double.parse(_price.text.trim()),
        available: _available,
        quantity: quantityText.isEmpty ? null : int.parse(quantityText),
        clearQuantity: quantityText.isEmpty && hadQuantity,
        lowStockThreshold: int.tryParse(_threshold.text.trim()),
        expiryDate: _expiry == null ? null : apiDate(_expiry!),
        clearExpiry: _expiry == null && widget.existing?.expiryDate != null,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(String? value) => value == null || value.trim().isEmpty
      ? context.tr('هذا الحقل مطلوب', 'This field is required')
      : null;

  String? _wholeNumber(String? value, {bool optional = false}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty)
      return optional
          ? null
          : context.tr('هذا الحقل مطلوب', 'This field is required');
    final n = int.tryParse(text);
    return n == null || n < 0
        ? context.tr('أدخل رقمًا صحيحًا.', 'Enter a whole number.')
        : null;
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
                ? context.tr(
                    'تعديل ${widget.existing!.name}',
                    'Edit ${widget.existing!.name}',
                  )
                : context.tr(
                    'إضافة دواء إلى المخزون',
                    'Add a medicine to the stock',
                  ),
            style: const TextStyle(
              color: shifaInk,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 14),
          if (!_editing) ...[
            if (!_createNew)
              Autocomplete<Medicine>(
                displayStringForOption: (m) => '${m.name} · ${m.strength}',
                optionsBuilder: (value) async {
                  final query = value.text.trim();
                  if (query.length < 2) return const <Medicine>[];
                  try {
                    return await ApiClient.fetchMedicines(query);
                  } catch (_) {
                    return const <Medicine>[];
                  }
                },
                onSelected: (m) => _picked = m,
                fieldViewBuilder:
                    (context, controller, focusNode, onSubmitted) =>
                        TextFormField(
                          controller: controller,
                          focusNode: focusNode,
                          decoration: InputDecoration(
                            labelText: context.tr(
                              'ابحث عن دواء في الكتالوج',
                              'Search the catalog',
                            ),
                            prefixIcon: const Icon(Icons.search),
                            border: const OutlineInputBorder(),
                          ),
                          onChanged: (_) => _picked = null,
                        ),
              )
            else ...[
              TextFormField(
                controller: _newName,
                decoration: InputDecoration(
                  labelText: context.tr('الاسم التجاري', 'Name'),
                  border: const OutlineInputBorder(),
                ),
                validator: _required,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _newGeneric,
                decoration: InputDecoration(
                  labelText: context.tr(
                    'الاسم العلمي (بالإنجليزية)',
                    'Generic name (English)',
                  ),
                  border: const OutlineInputBorder(),
                ),
                validator: _required,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _newStrength,
                decoration: InputDecoration(
                  labelText: context.tr('التركيز والعبوة', 'Strength and pack'),
                  border: const OutlineInputBorder(),
                ),
                validator: _required,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _newCategory,
                decoration: InputDecoration(
                  labelText: context.tr('الفئة', 'Category'),
                  border: const OutlineInputBorder(),
                ),
                validator: _required,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _newRx,
                onChanged: (v) => setState(() => _newRx = v),
                title: Text(
                  context.tr('يتطلب وصفة طبية', 'Needs a prescription'),
                ),
              ),
            ],
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => setState(() => _createNew = !_createNew),
                child: Text(
                  _createNew
                      ? context.tr(
                          'اختيار من الكتالوج',
                          'Pick from the catalog',
                        )
                      : context.tr(
                          'الدواء غير موجود؟ أضفه إلى الكتالوج',
                          'Not there? Add it to the catalog',
                        ),
                ),
              ),
            ),
            const SizedBox(height: 4),
          ],
          TextFormField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: context.tr('السعر (₪)', 'Price (₪)'),
              border: const OutlineInputBorder(),
            ),
            validator: (value) {
              final n = double.tryParse(value?.trim() ?? '');
              return n == null || n < 0
                  ? context.tr('أدخل سعرًا صحيحًا.', 'Enter a valid price.')
                  : null;
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _quantity,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: context.tr(
                      'الكمية (اختياري)',
                      'Quantity (optional)',
                    ),
                    helperText: context.tr(
                      'اتركها فارغة إن كنت لا تحصي الوحدات',
                      'Leave empty if you do not count units',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) => _wholeNumber(v, optional: true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _threshold,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: context.tr('حد التنبيه', 'Low-stock alert at'),
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) => _wholeNumber(v, optional: true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickExpiry,
                  icon: const Icon(Icons.event_outlined),
                  label: Text(
                    _expiry == null
                        ? context.tr(
                            'تاريخ الانتهاء (اختياري)',
                            'Expiry date (optional)',
                          )
                        : context.tr(
                            'ينتهي ${formatDate(_expiry)}',
                            'Expires ${formatDate(_expiry)}',
                          ),
                  ),
                ),
              ),
              if (_expiry != null)
                IconButton(
                  onPressed: () => setState(() => _expiry = null),
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _available,
            onChanged: (value) => setState(() => _available = value),
            title: Text(context.tr('متوفر للبيع', 'Available for sale')),
            subtitle: Text(
              context.tr(
                'الكمية صفر تجعل الدواء غير متوفر تلقائيًا.',
                'A quantity of 0 makes it unavailable automatically.',
              ),
            ),
          ),
          const SizedBox(height: 6),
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
