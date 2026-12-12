import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/pharmacy_catalog.dart';
import '../../models/platform_models.dart';
import '../../services/platform_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';
import '../../widgets/product_card.dart';

/// Health and beauty products published by the pharmacies.
class HealthProductsScreen extends StatefulWidget {
  const HealthProductsScreen({super.key});

  @override
  State<HealthProductsScreen> createState() => _HealthProductsScreenState();
}

class _HealthProductsScreenState extends State<HealthProductsScreen> {
  String? _category;
  String _query = '';

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('منتجات صحية وتجميلية', 'Health and beauty'),
    selectedIndex: 13,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr(
            'منتجات صحية وتجميلية',
            'Health and beauty products',
          ),
          subtitle: context.tr(
            'الأسعار كما نشرتها الصيدليات. الشراء من الصيدلية مباشرة، لا عبر التطبيق.',
            'Prices as the pharmacies publish them. Buy from the pharmacy itself, not through the app.',
          ),
        ),
        TextField(
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded),
            labelText: context.tr('ابحث عن منتج', 'Search products'),
            border: const OutlineInputBorder(),
          ),
          onChanged: (value) => setState(() => _query = value.trim()),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        Wrap(
          spacing: ShifaSpacing.xs,
          runSpacing: ShifaSpacing.xs,
          children: [
            for (final key in <String?>[null, ...productCategories.keys])
              ChoiceChip(
                label: Text(
                  key == null
                      ? context.tr('الكل', 'All')
                      : context.tr(
                          productCategories[key]!.$1,
                          productCategories[key]!.$2,
                        ),
                ),
                selected: _category == key,
                selectedColor: ShifaColors.selectedSurface,
                onSelected: (_) => setState(() => _category = key),
              ),
          ],
        ),
        const SizedBox(height: ShifaSpacing.md),
        AsyncSection<List<Product>>(
          key: ValueKey('$_category|$_query'),
          load: () =>
              PlatformApi.products(search: _query, category: _category),
          builder: (context, products, _) => products.isEmpty
              ? EmptyState(
                  icon: Icons.spa_outlined,
                  title: _query.isEmpty && _category == null
                      ? context.tr(
                          'لم تنشر الصيدليات منتجات بعد.',
                          'No pharmacy has published products yet.',
                        )
                      : context.tr(
                          'لا توجد منتجات مطابقة.',
                          'No products match.',
                        ),
                )
              : CardGrid(
                  children: [
                    for (final product in products)
                      ProductCard(product, showPharmacy: true),
                  ],
                ),
        ),
      ],
    ),
  );
}
