import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/admin_models.dart';
import '../../models/json_helpers.dart';
import '../../models/order.dart';
import '../../models/platform_models.dart';
import '../../services/admin_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin/admin_charts.dart';
import '../../widgets/admin/admin_ui.dart';
import '../../widgets/admin_widgets.dart';
import '../../widgets/common_widgets.dart';

/// Every order on the platform: totals, a searchable list, and cancelling one
/// that is stuck.
class AdminOrdersPage extends StatefulWidget {
  const AdminOrdersPage({super.key});

  @override
  State<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends State<AdminOrdersPage> {
  int _days = 30;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdminPageHeader(
        title: context.tr('الطلبات', 'Orders'),
        subtitle: context.tr(
          'متابعة الطلبات على مستوى المنصة كلها.',
          'Orders across the whole platform.',
        ),
        actions: [
          FilterChips<int>(
            options: {
              7: context.tr('7 أيام', '7 days'),
              30: context.tr('30 يومًا', '30 days'),
              90: context.tr('90 يومًا', '90 days'),
            },
            selected: _days,
            onSelected: (days) => setState(() => _days = days),
          ),
        ],
      ),
      AsyncSection<ReportSummary>(
        key: ValueKey('orders$_days'),
        load: () => PlatformAdminApi.summary(lastDays(_days)),
        builder: (context, s, _) => _summary(context, s),
      ),
      const _OrderList(),
    ],
  );

  Widget _summary(BuildContext context, ReportSummary s) {
    int count(List<String> statuses) =>
        statuses.fold(0, (sum, status) => sum + (s.byStatus[status] ?? 0));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminTileGrid(
          children: [
            StatTile(
              label: context.tr('طلبات الفترة', 'Orders in period'),
              value: '${s.totalOrders}',
              icon: Icons.receipt_long_outlined,
              color: ShifaColors.info,
            ),
            StatTile(
              label: context.tr('قيد التنفيذ', 'In progress'),
              value:
                  '${count(['awaiting_prescription', 'pending', 'confirmed', 'preparing', 'ready', 'out_for_delivery'])}',
              icon: Icons.hourglass_bottom_rounded,
              color: ShifaColors.warning,
            ),
            StatTile(
              label: context.tr('اكتملت', 'Done'),
              value: '${count(['completed'])}',
              icon: Icons.check_circle_outline_rounded,
              color: ShifaColors.success,
            ),
            StatTile(
              label: context.tr('أُلغيت أو رُفضت', 'Cancelled or rejected'),
              value: '${count(['cancelled', 'rejected'])}',
              icon: Icons.cancel_outlined,
              color: ShifaColors.error,
            ),
            StatTile(
              label: context.tr('متوسط قيمة الطلب', 'Average order'),
              value: shekel(s.averageOrderValue),
              icon: Icons.balance_outlined,
            ),
          ],
        ),
        AdminColumns(
          children: [
            AdminPanel(
              title: context.tr('حسب الحالة', 'By status'),
              child: RankBars(
                emptyText: context.tr(
                  'لا توجد طلبات في هذه الفترة.',
                  'No orders in this period.',
                ),
                items: [
                  for (final entry in s.byStatus.entries)
                    if (entry.value > 0)
                      (
                        label: orderStatusLabel(context, entry.key),
                        value: entry.value.toDouble(),
                        display: '${entry.value}',
                      ),
                ],
              ),
            ),
            AdminPanel(
              title: context.tr(
                'طريقة الاستلام (الطلبات المكتملة)',
                'Fulfilment (completed orders)',
              ),
              child: SegmentBar(
                emptyText: context.tr(
                  'لا توجد طلبات مكتملة بعد.',
                  'No completed orders yet.',
                ),
                parts: [
                  (
                    label: context.tr('استلام من الصيدلية', 'Pickup'),
                    value: s.pickupOrders,
                  ),
                  (
                    label: context.tr('توصيل', 'Delivery'),
                    value: s.deliveryOrders,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

const _statuses = [
  'awaiting_prescription',
  'pending',
  'confirmed',
  'preparing',
  'ready',
  'out_for_delivery',
  'completed',
  'rejected',
  'cancelled',
];

Color _statusColor(String status) => switch (status) {
  'completed' => ShifaColors.success,
  'rejected' || 'cancelled' => ShifaColors.error,
  _ => ShifaColors.warning,
};

class _OrderList extends StatefulWidget {
  const _OrderList();

  @override
  State<_OrderList> createState() => _OrderListState();
}

class _OrderListState extends State<_OrderList> {
  final _search = TextEditingController();
  String _status = '';
  int _version = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(AdminOrderRow row) async {
    final cancelled = await showDialog<bool>(
      context: context,
      builder: (_) => _OrderDialog(row.id),
    );
    if (cancelled == true && mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) => AdminPanel(
    title: context.tr('قائمة الطلبات', 'All orders'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSearchField(
          controller: _search,
          hint: context.tr(
            'رقم الطلب أو اسم المريض أو الصيدلية',
            'Order number, patient or pharmacy',
          ),
          onChanged: () => setState(() => _version++),
        ),
        const SizedBox(height: ShifaSpacing.xs),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: DropdownButton<String>(
              value: _status,
              isExpanded: true,
              items: [
              DropdownMenuItem(
                value: '',
                child: Text(context.tr('كل الحالات', 'Every status')),
              ),
              for (final status in _statuses)
                DropdownMenuItem(
                  value: status,
                  child: Text(orderStatusLabel(context, status)),
                ),
            ],
              onChanged: (value) => setState(() {
                _status = value ?? '';
                _version++;
              }),
            ),
          ),
        ),
        const SizedBox(height: ShifaSpacing.xs),
        AsyncSection<List<AdminOrderRow>>(
          key: ValueKey('order-list-$_version'),
          load: () => PlatformAdminApi.orders(
            status: _status,
            search: _search.text.trim(),
          ),
          builder: (context, orders, _) => orders.isEmpty
              ? EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: context.tr('لا توجد طلبات.', 'No orders.'),
                )
              : AdminTable<AdminOrderRow>(
                  rows: orders,
                  onTap: _open,
                  columns: [
                    AdminColumn(
                      context.tr('الطلب', 'Order'),
                      flex: 3,
                      sortBy: (o) => o.id,
                      cell: (context, o) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '#${o.id} · ${o.customerName}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${o.pharmacyName} · ${ltr(formatDate(o.createdAt))}',
                            style: TextStyle(
                              color: ShifaColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AdminColumn(
                      context.tr('الحالة', 'Status'),
                      flex: 2,
                      sortBy: (o) => o.status,
                      cell: (context, o) => Pill(
                        label: orderStatusLabel(context, o.status),
                        color: _statusColor(o.status),
                      ),
                    ),
                    AdminColumn(
                      context.tr('المجموع', 'Total'),
                      sortBy: (o) => o.total,
                      cell: (context, o) => Text(shekel(o.total)),
                    ),
                  ],
                ),
        ),
      ],
    ),
  );
}

/// One order for the administrator. Pops true after cancelling it.
class _OrderDialog extends StatelessWidget {
  const _OrderDialog(this.id);

  final int id;

  Future<void> _cancel(BuildContext context) async {
    final reason = await askForText(
      context,
      title: context.tr('إلغاء الطلب #$id', 'Cancel order #$id'),
      label: context.tr(
        'سبب الإلغاء (يظهر للمريض والصيدلية)',
        'Reason (the patient and pharmacy see it)',
      ),
      required: true,
      confirmLabel: context.tr('إلغاء الطلب', 'Cancel order'),
    );
    if (reason == null || !context.mounted) return;
    try {
      await PlatformAdminApi.cancelOrder(id, reason);
      if (context.mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (context.mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('الطلب #$id', 'Order #$id')),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: AsyncSection<OrderDetail>(
          load: () => PlatformAdminApi.order(id),
          builder: (context, order, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DetailRow(
                context.tr('الحالة', 'Status'),
                orderStatusLabel(context, order.status),
              ),
              DetailRow(context.tr('المريض', 'Patient'), order.customerName),
              DetailRow(
                context.tr('الصيدلية', 'Pharmacy'),
                order.pharmacyName,
              ),
              DetailRow(
                context.tr('الاستلام', 'Fulfilment'),
                order.fulfillment == 'delivery'
                    ? '${context.tr('توصيل', 'Delivery')} · ${order.deliveryArea ?? ''}'
                    : context.tr('استلام من الصيدلية', 'Pickup'),
              ),
              if (order.cancelReason != null)
                DetailRow(
                  context.tr('سبب الإلغاء', 'Cancelled because'),
                  order.cancelReason!,
                ),
              const Divider(),
              for (final item in order.items)
                DetailRow(
                  '${item.quantity} ×',
                  '${item.name} ${item.strength} · ${shekel(item.unitPrice)}',
                ),
              DetailRow(context.tr('المجموع', 'Total'), shekel(order.total)),
              if (!const [
                'completed',
                'rejected',
                'cancelled',
              ].contains(order.status))
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => _cancel(context),
                    icon: Icon(Icons.cancel_outlined, color: ShifaColors.error),
                    label: Text(
                      context.tr('إلغاء الطلب', 'Cancel order'),
                      style: TextStyle(color: ShifaColors.error),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      FilledButton(
        onPressed: () => Navigator.of(context).pop(false),
        child: Text(context.tr('إغلاق', 'Close')),
      ),
    ],
  );
}
