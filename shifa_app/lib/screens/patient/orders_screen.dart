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
                  CardGrid(
                    children: [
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
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.receipt_long_outlined,
    title: context.tr('لا توجد طلبات بعد', 'No orders yet'),
    message: context.tr(
      'ابحث عن دواء وأضفه إلى السلة ثم أتمم الطلب مع الصيدلية.',
      'Find a medicine, add it to the cart, then place your order with a pharmacy.',
    ),
    actionLabel: context.tr('تصفّح الأدوية', 'Browse medicines'),
    onAction: () => Navigator.of(context).pushNamed(AppRoutes.patientMedicines),
  );
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order, required this.onTap});

  final OrderSummary order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(bottom: ShifaSpacing.sm),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(ShifaRadii.card),
      child: SectionCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.all(ShifaSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('طلب رقم ${order.id}', 'Order #${order.id}'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: ShifaColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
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
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: ShifaColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: ShifaSpacing.md,
              runSpacing: ShifaSpacing.xs,
              children: [
                _Meta(
                  Icons.shopping_basket_outlined,
                  context.tr(
                    '${order.itemCount} صنف',
                    '${order.itemCount} item(s)',
                  ),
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
              style: TextStyle(
                color: ShifaColors.primaryDark,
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
      Icon(icon, size: 16, color: ShifaColors.textSecondary),
      const SizedBox(width: ShifaSpacing.xxs),
      Text(
        text,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: ShifaColors.textSecondary),
      ),
    ],
  );
}
