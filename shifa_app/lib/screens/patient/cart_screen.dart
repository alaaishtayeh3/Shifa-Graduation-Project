import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/cart_item.dart';
import 'cart_comparison_screen.dart';
import '../../services/cart_store.dart';
import '../../theme_tokens.dart';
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
              Text(
                context.tr('سلة المشتريات', 'Cart'),
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                context.tr(
                  'الأسعار المعروضة قد تتغير حتى تؤكد الصيدلية الطلب. أتمم الطلب مع كل صيدلية على حدة.',
                  'Prices may change until the pharmacy confirms the order. Place the order with each pharmacy separately.',
                ),
                style: const TextStyle(color: shifaMuted, height: 1.5),
              ),
              const SizedBox(height: 18),
              if (items.isEmpty)
                _EmptyCart(
                  onBrowse: () =>
                      Navigator.of(context)
                          .pushNamed(AppRoutes.patientMedicines),
                )
              else ...[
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
                  label: Text(context.tr('قارن تكلفة القائمة', 'Compare the cost of the list')),
                ),
                const SizedBox(height: 14),
                for (final entry in groups.entries)
                  _PharmacyGroup(
                    pharmacyName: entry.value.first.pharmacyName,
                    pharmacyArea: entry.value.first.pharmacyArea,
                    items: entry.value,
                    subtotal: cart.subtotalForPharmacy(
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
                  style: const TextStyle(
                    color: shifaMuted,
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

  Map<String, List<CartItem>> _groupByPharmacy(List<CartItem> items) {
    final groups = <String, List<CartItem>>{};
    for (final item in items) {
      final key = '${item.pharmacyName}\u0000${item.pharmacyArea}';
      groups.putIfAbsent(key, () => []).add(item);
    }
    return groups;
  }
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart({required this.onBrowse});
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xFFE9F0EC)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(26),
      child: Column(
        children: [
          const Icon(
            Icons.shopping_basket_outlined,
            color: shifaGreen,
            size: 42,
          ),
          const SizedBox(height: 12),
          Text(
            context.tr('السلة فارغة حاليًا', 'Your cart is empty'),
            style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onBrowse,
            icon: const Icon(Icons.medication_outlined),
            label: Text(context.tr('تصفّح الأدوية', 'Browse medicines')),
          ),
        ],
      ),
    ),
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
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE9F0EC)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.local_pharmacy_outlined, color: shifaGreen),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pharmacyName,
                        style: const TextStyle(
                          color: shifaInk,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        pharmacyArea,
                        style: const TextStyle(color: shifaMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            for (final item in items)
              _CartLine(
                item: item,
                onQuantityChanged: onQuantityChanged,
                onRemove: onRemove,
              ),
            const Divider(height: 22),
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('المجموع الفرعي للصيدلية', 'Pharmacy subtotal'),
                    style: TextStyle(
                      color: shifaInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${subtotal.toStringAsFixed(2)} ₪',
                  style: const TextStyle(
                    color: shifaDeepGreen,
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onCheckout,
              icon: const Icon(Icons.shopping_cart_checkout_rounded),
              label: Text(context.tr('إتمام الطلب مع هذه الصيدلية', 'Place the order with this pharmacy')),
            ),
          ],
        ),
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
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFF8FBF9),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: const Color(0xFFE8EFEB)),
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
                    style: const TextStyle(
                      color: shifaInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.medicine.strength,
                    style: const TextStyle(color: shifaMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: context.tr('حذف من السلة', 'Remove from cart'),
              onPressed: () => onRemove(item),
              icon: const Icon(Icons.delete_outline_rounded),
              color: shifaMuted,
              visualDensity: VisualDensity.compact,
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
              style: const TextStyle(color: shifaDeepGreen, fontSize: 13),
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
                  visualDensity: VisualDensity.compact,
                ),
                Text(
                  '${item.quantity}',
                  style: const TextStyle(
                    color: shifaInk,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                IconButton(
                  tooltip: context.tr('زيادة الكمية', 'Increase quantity'),
                  onPressed: () => onQuantityChanged(item, item.quantity + 1),
                  icon: const Icon(Icons.add_circle_outline_rounded),
                  color: shifaGreen,
                  visualDensity: VisualDensity.compact,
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
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xFFEAF6F0),
      borderRadius: BorderRadius.circular(17),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            context.tr('الإجمالي العام', 'Grand total'),
            style: const TextStyle(
              color: shifaDeepGreen,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Text(
          '${total.toStringAsFixed(2)} ₪',
          style: const TextStyle(
            color: shifaDeepGreen,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}
