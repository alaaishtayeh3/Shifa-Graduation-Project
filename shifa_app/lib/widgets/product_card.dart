import 'package:flutter/material.dart';

import '../app/app_routes.dart';
import '../l10n/app_locale.dart';
import '../models/json_helpers.dart';
import '../models/pharmacy_catalog.dart';
import '../models/platform_models.dart';
import '../theme_tokens.dart';
import 'common_widgets.dart';

/// A pharmacy's product with its price. With [showPharmacy] it names the seller
/// and opens that pharmacy's page.
class ProductCard extends StatelessWidget {
  const ProductCard(this.product, {super.key, this.showPharmacy = false});

  final Product product;
  final bool showPharmacy;

  @override
  Widget build(BuildContext context) {
    final category = productCategories[product.category];
    final seller = showPharmacy ? product.pharmacyName : null;
    return SectionCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        leading: const Icon(Icons.spa_outlined, color: ShifaColors.primary),
        title: Text(product.name),
        subtitle: Text(
          [
            if (category != null) context.tr(category.$1, category.$2),
            if (seller != null) '$seller · ${product.area}',
          ].join('\n'),
        ),
        trailing: Text(
          shekel(product.price),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        onTap: seller == null
            ? null
            : () => Navigator.of(context).pushNamed(
                AppRoutes.patientPharmacyDetail,
                arguments: product.pharmacyId,
              ),
      ),
    );
  }
}
