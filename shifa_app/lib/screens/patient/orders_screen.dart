import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/json_helpers.dart';
import '../../models/order.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// The patient's orders, newest first.
class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('طلباتي', 'My orders'),
    selectedIndex: 8,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('طلباتي', 'My orders'),
          subtitle: context.tr(
            'تابع حالة طلباتك وارفع الوصفات المطلوبة.',
            'Follow your orders and upload the prescriptions they need.',
          ),
        ),
        AuthGate(
          roles: const {'patient'},
          builder: (context) => AsyncSection<List<OrderSummary>>(
            load: OrdersApi.list,
            builder: (context, orders, reload) {
              if (orders.isEmpty) return const _NoOrders();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: reload,
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(context.tr('تحديث', 'Refresh')),
                    ),
                  ),
                  for (final order in orders)
                    _OrderTile(
                      order: order,
                      onTap: () async {
                        await Navigator.of(context).pushNamed(
                          AppRoutes.patientOrderDetail,
                          arguments: order.id,
                        );
                        await reload();
                      },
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

class _NoOrders extends StatelessWidget {
  const _NoOrders();

  @override
  Widget build(BuildContext context) => SectionCard(
    padding: const EdgeInsets.all(26),
    child: Column(
      children: [
        const Icon(Icons.receipt_long_outlined, color: shifaGreen, size: 42),
        const SizedBox(height: 12),
        Text(
          context.tr('لا توجد طلبات بعد', 'No orders yet'),
          style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          context.tr(
            'ابحث عن دواء وأضفه إلى السلة ثم أتمم الطلب مع الصيدلية.',
            'Find a medicine, add it to the cart, then place your order with a pharmacy.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(color: shifaMuted, height: 1.5),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pushNamed(AppRoutes.patientMedicines),
          icon: const Icon(Icons.medication_outlined),
          label: Text(context.tr('تصفّح الأدوية', 'Browse medicines')),
        ),
      ],
    ),
  );
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order, required this.onTap});

  final OrderSummary order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: SectionCard(
        margin: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('طلب رقم ${order.id}', 'Order #${order.id}'),
                    style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                StatusChip(
                  label: orderStatusLabel(context, order.status),
                  color: orderStatusColor(order.status),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              order.pharmacyName ?? '',
              style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                _Meta(
                  Icons.shopping_basket_outlined,
                  context.tr('${order.itemCount} صنف', '${order.itemCount} item(s)'),
                ),
                _Meta(
                  order.fulfillment == 'delivery'
                      ? Icons.delivery_dining_outlined
                      : Icons.storefront_outlined,
                  order.fulfillment == 'delivery'
                      ? context.tr('توصيل', 'Delivery')
                      : context.tr('استلام', 'Pickup'),
                ),
                _Meta(Icons.schedule_rounded, formatDateTime(order.createdAt)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              shekel(order.total),
              style: const TextStyle(
                color: shifaDeepGreen,
                fontWeight: FontWeight.w800,
                fontSize: 17,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Meta extends StatelessWidget {
  const _Meta(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: shifaMuted),
      const SizedBox(width: 4),
      Text(text, style: const TextStyle(color: shifaMuted, fontSize: 12.5)),
    ],
  );
}
