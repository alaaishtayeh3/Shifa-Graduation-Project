import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/json_helpers.dart';
import '../../models/pharmacy_catalog.dart';
import '../../models/platform_models.dart';
import '../../services/admin_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin/admin_ui.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/form_dialog.dart';

typedef _Data = ({Set<String> services, List<Product> products});

Future<_Data> _load() async {
  final (services, products) = await (
    PharmacyAdminApi.services(),
    PharmacyAdminApi.products(),
  ).wait;
  return (services: services.toSet(), products: products);
}

/// The pharmacy's extra services and its health and beauty products, as patients
/// see them.
class PharmacyServicesTab extends StatefulWidget {
  const PharmacyServicesTab({super.key});

  @override
  State<PharmacyServicesTab> createState() => _PharmacyServicesTabState();
}

class _PharmacyServicesTabState extends State<PharmacyServicesTab> {
  int _version = 0;

  /// Runs a change and reloads, so the page shows what the server really has.
  Future<void> _change(Future<void> Function() change) async {
    try {
      await change();
    } catch (error) {
      if (mounted) showError(context, error);
    }
    if (mounted) setState(() => _version++);
  }

  Future<void> _edit([Product? product]) async {
    var category = product?.category ?? productCategories.keys.first;
    final saved = await showFormDialog(
      context,
      title: product == null
          ? context.tr('منتج جديد', 'New product')
          : context.tr('تعديل المنتج', 'Edit product'),
      submitLabel: product == null
          ? context.tr('إضافة', 'Add')
          : context.tr('حفظ', 'Save'),
      fields: [
        FieldSpec(
          'name',
          context.tr('اسم المنتج', 'Product name'),
          initial: product?.name ?? '',
        ),
        FieldSpec(
          'price',
          context.tr('السعر (₪)', 'Price (₪)'),
          initial: product == null ? '' : product.price.toStringAsFixed(2),
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          validator: (value) => (double.tryParse(value) ?? 0) <= 0
              ? context.tr('أدخل سعرًا أكبر من صفر.', 'Enter a price above zero.')
              : null,
        ),
      ],
      extra: (context, refresh) => [
        DropdownButtonFormField<String>(
          initialValue: category,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: context.tr('التصنيف', 'Category'),
            border: const OutlineInputBorder(),
          ),
          items: [
            for (final entry in productCategories.entries)
              DropdownMenuItem(
                value: entry.key,
                child: Text(context.tr(entry.value.$1, entry.value.$2)),
              ),
          ],
          onChanged: (value) => category = value ?? category,
        ),
      ],
      onSubmit: (values) => PharmacyAdminApi.saveProduct(
        id: product?.id,
        name: values['name']!,
        category: category,
        price: double.parse(values['price']!),
        available: product?.available ?? true,
      ),
    );
    if (saved && mounted) setState(() => _version++);
  }

  Future<void> _remove(Product product) async {
    final sure = await confirmAction(
      context,
      title: context.tr('حذف المنتج', 'Delete product'),
      message: context.tr(
        'حذف «${product.name}»؟',
        'Delete "${product.name}"?',
      ),
      confirmLabel: context.tr('حذف', 'Delete'),
    );
    if (sure) await _change(() => PharmacyAdminApi.deleteProduct(product.id));
  }

  String _category(BuildContext context, String key) {
    final names = productCategories[key];
    return names == null ? key : context.tr(names.$1, names.$2);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdminPageHeader(
        title: context.tr('الخدمات والمنتجات', 'Services and products'),
        subtitle: context.tr(
          'ما تقدمه صيدليتك غير الأدوية. يظهر للمرضى فورًا.',
          'What your pharmacy offers besides medicines. Patients see it at once.',
        ),
      ),
      AsyncSection<_Data>(
        key: ValueKey('services-$_version'),
        load: _load,
        builder: (context, data, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AdminPanel(
              title: context.tr('خدمات الصيدلية', 'Pharmacy services'),
              child: Wrap(
                spacing: ShifaSpacing.xs,
                runSpacing: ShifaSpacing.xs,
                children: [
                  for (final entry in pharmacyServices.entries)
                    FilterChip(
                      label: Text(context.tr(entry.value.$1, entry.value.$2)),
                      selected: data.services.contains(entry.key),
                      onSelected: (selected) => _change(
                        () => PharmacyAdminApi.saveServices({
                          ...data.services.where((s) => s != entry.key),
                          if (selected) entry.key,
                        }),
                      ),
                    ),
                ],
              ),
            ),
            AdminPanel(
              title: context.tr(
                'منتجات صحية وتجميلية',
                'Health and beauty products',
              ),
              actions: [
                FilledButton.icon(
                  onPressed: _edit,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(context.tr('منتج جديد', 'New product')),
                ),
              ],
              child: data.products.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: ShifaSpacing.lg,
                      ),
                      child: Text(
                        context.tr('لم تضف أي منتج بعد.', 'No products yet.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: ShifaColors.textSecondary),
                      ),
                    )
                  : Column(
                      children: [
                        for (final product in data.products)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.spa_outlined,
                              color: ShifaColors.primary,
                            ),
                            title: Text(product.name),
                            subtitle: Text(
                              [
                                _category(context, product.category),
                                shekel(product.price),
                                if (!product.available)
                                  context.tr(
                                    'مخفي عن المرضى',
                                    'Hidden from patients',
                                  ),
                              ].join(' · '),
                            ),
                            onTap: () => _edit(product),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: product.available
                                      ? context.tr('إخفاء', 'Hide')
                                      : context.tr('إظهار', 'Show'),
                                  onPressed: () => _change(
                                    () => PharmacyAdminApi.saveProduct(
                                      id: product.id,
                                      name: product.name,
                                      category: product.category,
                                      price: product.price,
                                      available: !product.available,
                                    ),
                                  ),
                                  icon: Icon(
                                    product.available
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                                IconButton(
                                  tooltip: context.tr('حذف', 'Delete'),
                                  onPressed: () => _remove(product),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    ],
  );
}
