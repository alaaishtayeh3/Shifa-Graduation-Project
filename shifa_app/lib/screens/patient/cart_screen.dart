import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/cart_item.dart';
import '../../models/json_helpers.dart';
import 'cart_comparison_screen.dart';
import 'cart_review_screen.dart';
import '../../services/cart_store.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key, this.previewStore, this.previewOffers});

  final CartStore? previewStore;
  final Map<String, List<Map<String, dynamic>>>? previewOffers;

  @override
  Widget build(BuildContext context) {
    final cart = previewStore ?? CartStore.instance;
    return AnimatedBuilder(
      animation: cart,
      builder: (context, _) {
        final items = cart.items;
        final groups = _groupByPharmacy(items);

        return PatientShell(
          title: context.tr('سلة المشتريات', 'Cart'),
          selectedIndex: 7,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeading(title: context.tr('سلة المشتريات', 'Cart')),
              Text(
                context.tr(
                  'الأسعار المعروضة قد تتغير حتى تؤكد الصيدلية الطلب. أتمم الطلب مع كل صيدلية على حدة.',
                  'Prices may change until the pharmacy confirms the order. Place the order with each pharmacy separately.',
                ),
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: ShifaColors.textSecondary, height: 1.5),
              ),
              const SizedBox(height: ShifaSpacing.md),
              if (items.isEmpty) ...[
                _EmptyCart(
                  onBrowse: () =>
                      Navigator.of(context)
                          .pushNamed(AppRoutes.patientMedicines),
                ),
                const _PrescriptionShortcut(),
              ]
              else ...[
                OutlinedButton.icon(
                  key: const ValueKey('review-entire-cart'),
                  onPressed: () {
                    if (previewStore != null) {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              CartReviewScreen(cart: cart, previewOnly: true),
                        ),
                      );
                    } else {
                      Navigator.of(context)
                          .pushNamed(AppRoutes.patientCartReview);
                    }
                  },
                  icon: const Icon(Icons.fact_check_outlined),
                  label: Text(
                    context.tr('مراجعة السلة كاملة', 'Review entire cart'),
                  ),
                ),
                const SizedBox(height: ShifaSpacing.sm),
                FilledButton.icon(
                  onPressed: () {
                    if (previewOffers != null) {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CartComparisonScreen(
                            items: items,
                            previewOffers: previewOffers,
                          ),
                        ),
                      );
                    } else {
                      Navigator.of(context).pushNamed(
                        AppRoutes.patientCartComparison,
                        arguments: items,
                      );
                    }
                  },
                  icon: const Icon(Icons.compare_arrows_rounded),
                  label: Text(
                    context.tr(
                      'قارن تكلفة القائمة',
                      'Compare the cost of the list',
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                for (final entry in groups.entries)
                  _PharmacyGroup(
                    pharmacyName: entry.value.first.pharmacyName,
                    pharmacyArea: entry.value.first.pharmacyArea,
                    items: entry.value,
                    subtotal: cart.subtotalForPharmacy(
                      pharmacyId: entry.key.pharmacyId,
                      pharmacyName: entry.value.first.pharmacyName,
                      pharmacyArea: entry.value.first.pharmacyArea,
                    ),
                    onQuantityChanged: cart.setQuantity,
                    onRemove: cart.remove,
                    onCheckout: () => Navigator.of(context).pushNamed(
                      AppRoutes.patientCheckout,
                      arguments: entry.value,
                    ),
                  ),
                const SizedBox(height: 4),
                _TotalCard(total: cart.total),
                const SizedBox(height: 10),
                Text(
                  context.tr(
                    'الإجمالي هو مجموع أسعار الأدوية المعروضة فقط. تُضاف رسوم التوصيل ويُؤكَّد السعر عند إتمام الطلب مع كل صيدلية.',
                    'The total is only the sum of the medicine prices. Delivery fees are added and prices confirmed when you place the order with each pharmacy.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ShifaColors.textSecondary,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Map<CartPharmacyIdentity, List<CartItem>> _groupByPharmacy(
    List<CartItem> items,
  ) {
    final groups = <CartPharmacyIdentity, List<CartItem>>{};
    for (final item in items) {
      final key = item.pharmacyIdentity;
      groups.putIfAbsent(key, () => []).add(item);
    }
    return groups;
  }
}

/// Points patients who have a paper prescription to the reader, which fills the cart.
class _PrescriptionShortcut extends StatelessWidget {
  const _PrescriptionShortcut();

  @override
  Widget build(BuildContext context) => SectionCard(
    onTap: () =>
        Navigator.of(context).pushNamed(AppRoutes.patientPrescriptionReader),
    child: Row(
      children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: ShifaColors.primary.withValues(alpha: 0.12),
          child: Icon(
            Icons.document_scanner_outlined,
            color: ShifaColors.primary,
          ),
        ),
        const SizedBox(width: ShifaSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('عندك وصفة طبية؟', 'Have a prescription?'),
                style: TextStyle(
                  color: ShifaColors.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                context.tr(
                  'صوّرها، فنجد أدويتها في الصيدليات ونرفقها بطلبك.',
                  'Snap it: we find its medicines in pharmacies and attach it to your order.',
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
        Icon(
          context.isArabic
              ? Icons.chevron_left_rounded
              : Icons.chevron_right_rounded,
          color: ShifaColors.primary,
        ),
      ],
    ),
  );
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart({required this.onBrowse});
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.shopping_basket_outlined,
    title: context.tr('السلة فارغة حاليًا', 'Your cart is empty'),
    message: context.tr(
      'ابدأ بالبحث عن دواء وأضفه إلى السلة من الصيدلية المناسبة.',
      'Browse medicines and add an item from the pharmacy that suits you.',
    ),
    actionLabel: context.tr('تصفّح الأدوية', 'Browse medicines'),
    onAction: onBrowse,
  );
}

class _PharmacyGroup extends StatelessWidget {
  const _PharmacyGroup({
    required this.pharmacyName,
    required this.pharmacyArea,
    required this.items,
    required this.subtotal,
    required this.onQuantityChanged,
    required this.onRemove,
    required this.onCheckout,
  });

  final VoidCallback onCheckout;
  final String pharmacyName;
  final String pharmacyArea;
  final List<CartItem> items;
  final double subtotal;
  final void Function(CartItem item, int quantity) onQuantityChanged;
  final ValueChanged<CartItem> onRemove;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.all(ShifaSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_pharmacy_outlined,
                color: ShifaColors.primary,
              ),
              const SizedBox(width: ShifaSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pharmacyName,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: ShifaColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      pharmacyArea,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: ShifaColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: ShifaSpacing.xl),
          for (final item in items)
            _CartLine(
              item: item,
              onQuantityChanged: onQuantityChanged,
              onRemove: onRemove,
            ),
          const Divider(height: ShifaSpacing.xl),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('المجموع الفرعي للصيدلية', 'Pharmacy subtotal'),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: ShifaColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                shekel(subtotal),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: ShifaColors.primaryDark,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onCheckout,
            icon: const Icon(Icons.shopping_cart_checkout_rounded),
            label: Text(
              context.tr(
                'إتمام الطلب مع هذه الصيدلية',
                'Place the order with this pharmacy',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CartLine extends StatelessWidget {
  const _CartLine({
    required this.item,
    required this.onQuantityChanged,
    required this.onRemove,
  });

  final CartItem item;
  final void Function(CartItem item, int quantity) onQuantityChanged;
  final ValueChanged<CartItem> onRemove;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: ShifaSpacing.sm),
    padding: const EdgeInsets.all(ShifaSpacing.sm),
    decoration: BoxDecoration(
      color: ShifaColors.background,
      borderRadius: BorderRadius.circular(ShifaRadii.control),
      border: Border.all(color: ShifaColors.borderSubtle),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.medicine.name,
                    style: TextStyle(
                      color: ShifaColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.medicine.strength,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: ShifaColors.textSecondary),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: context.tr('حذف من السلة', 'Remove from cart'),
              onPressed: () => onRemove(item),
              icon: const Icon(Icons.delete_outline_rounded),
              color: ShifaColors.textSecondary,
              style: IconButton.styleFrom(
                minimumSize: const Size.square(ShifaSizes.touchTarget),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 6,
          children: [
            Text(
              '${item.unitPrice.toStringAsFixed(2)} ₪ × ${item.quantity} = ${item.lineTotal.toStringAsFixed(2)} ₪',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: ShifaColors.primaryDark,
                fontWeight: FontWeight.w700,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: context.tr('تقليل الكمية', 'Decrease quantity'),
                  onPressed: item.quantity > 1
                      ? () => onQuantityChanged(item, item.quantity - 1)
                      : null,
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                  style: IconButton.styleFrom(
                    minimumSize: const Size.square(ShifaSizes.touchTarget),
                  ),
                ),
                Text(
                  '${item.quantity}',
                  style: TextStyle(
                    color: ShifaColors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                IconButton(
                  tooltip: context.tr('زيادة الكمية', 'Increase quantity'),
                  onPressed: () => onQuantityChanged(item, item.quantity + 1),
                  icon: const Icon(Icons.add_circle_outline_rounded),
                  color: ShifaColors.primary,
                  style: IconButton.styleFrom(
                    minimumSize: const Size.square(ShifaSizes.touchTarget),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  );
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.total});
  final double total;

  @override
  Widget build(BuildContext context) => SectionCard(
    color: ShifaColors.selectedSurface,
    padding: const EdgeInsets.all(ShifaSpacing.md),
    child: Row(
      children: [
        Expanded(
          child: Text(
            context.tr('المجموع الفرعي للأدوية', 'Medicine subtotal'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: ShifaColors.primaryDark,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Text(
          shekel(total),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: ShifaColors.primaryDark,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}
