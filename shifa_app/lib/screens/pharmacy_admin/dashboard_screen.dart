import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/admin_models.dart';
import '../../models/json_helpers.dart';
import '../../models/order.dart';
import '../../models/pharmacy_profile.dart';
import '../../services/admin_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin/admin_ui.dart';
import '../../widgets/admin_widgets.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/announcement_list.dart';
import '../../widgets/not_connected_notice.dart';
import 'pharmacy_order_screen.dart';
import 'pharmacy_profile_tab.dart';
import 'pharmacy_services_tab.dart';
import 'pharmacy_stock_tab.dart';

/// The pharmacy manager's dashboard. Only a pharmacy manager with an assigned pharmacy can use it.
class PharmacistDashboardScreen extends StatelessWidget {
  const PharmacistDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) => AdminScaffold(
    title: context.tr('لوحة مدير الصيدلية', 'Pharmacy dashboard'),
    roles: const {'pharmacy_admin'},
    tabs: [
      AdminTab(
        label: context.tr('نظرة عامة', 'Overview'),
        icon: Icons.dashboard_outlined,
        body: const _OverviewTab(),
      ),
      AdminTab(
        label: context.tr('الطلبات', 'Orders'),
        icon: Icons.receipt_long_outlined,
        body: const _OrdersTab(),
      ),
      AdminTab(
        label: context.tr('المخزون', 'Stock'),
        icon: Icons.inventory_2_outlined,
        body: const PharmacyStockTab(),
      ),
      AdminTab(
        label: context.tr('الصيدلية', 'Pharmacy'),
        icon: Icons.storefront_outlined,
        body: const PharmacyProfileTab(),
      ),
      AdminTab(
        label: context.tr('التقارير', 'Reports'),
        icon: Icons.bar_chart_rounded,
        body: const ReportsView(platform: false),
      ),
      AdminTab(
        label: context.tr('التبرعات', 'Donations'),
        icon: Icons.volunteer_activism_outlined,
        body: const DonationReviewView(),
      ),
      AdminTab(
        label: context.tr('الخدمات', 'Services'),
        icon: Icons.medical_services_outlined,
        body: const PharmacyServicesTab(),
      ),
    ],
  );
}

class _OverviewTab extends StatefulWidget {
  const _OverviewTab();

  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab> {
  int _version = 0;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AsyncSection<PharmacyProfile>(
        key: ValueKey('overview-profile-$_version'),
        load: PharmacyAdminApi.profile,
        builder: (context, profile, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AdminPageHeader(
              title: profile.name,
              subtitle: profile.area,
              actions: [
                Pill(
                  icon: Icons.star_rounded,
                  color: ShifaColors.rating,
                  label: profile.averageRating == null
                      ? context.tr('لا تقييمات بعد', 'No ratings yet')
                      : '${profile.averageRating!.toStringAsFixed(1)} (${profile.ratingCount})',
                ),
                IconButton(
                  tooltip: context.tr('تحديث', 'Refresh'),
                  onPressed: () => setState(() => _version++),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            if (profile.suspended)
              NotConnectedNotice.warning(
                context.tr(
                  'إدارة المنصة أوقفت صيدليتك: لا يراها المرضى ولا تستقبل طلبات جديدة. تواصل مع الإدارة.',
                  'The platform suspended your pharmacy: patients do not see it and it takes no new orders. Contact the administrator.',
                ),
              ),
          ],
        ),
      ),
      const AnnouncementList(),
      AsyncSection<PharmacyAlerts>(
        key: ValueKey('overview-alerts-$_version'),
        load: PharmacyAdminApi.alerts,
        builder: (context, alerts, _) => _PharmacyAlertsSection(alerts: alerts),
      ),
      AdminColumns(
        flex: const [2, 3],
        children: [
          AsyncSection<ReportSummary>(
            key: ValueKey('overview-summary-$_version'),
            load: () => PharmacyAdminApi.summary(lastDays(30)),
            builder: (context, summary, _) => AdminTileGrid(
              children: [
                StatTile(
                  label: context.tr(
                    'إيراد آخر 30 يومًا',
                    'Revenue, last 30 days',
                  ),
                  value: shekel(summary.revenue),
                  icon: Icons.payments_outlined,
                ),
                StatTile(
                  label: context.tr('طلبات مكتملة', 'Completed orders'),
                  value: '${summary.completedOrders}',
                  icon: Icons.check_circle_outline,
                  color: ShifaColors.info,
                ),
              ],
            ),
          ),
          AsyncSection<List<SalesDay>>(
            key: ValueKey('overview-sales-$_version'),
            load: () => PharmacyAdminApi.salesByDay(lastDays(30)),
            builder: (context, days, _) => AdminPanel(
              title: context.tr('المبيعات اليومية', 'Sales per day'),
              child: SalesChart(days: days),
            ),
          ),
        ],
      ),
    ],
  );
}

/// Opens another tab of the dashboard (1 is orders, 2 is stock).
void _openTab(BuildContext context, int index) =>
    DefaultTabController.maybeOf(context)?.animateTo(index);

class _PharmacyAlertsSection extends StatelessWidget {
  const _PharmacyAlertsSection({required this.alerts});

  final PharmacyAlerts alerts;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdminTileGrid(
        children: [
          StatTile(
            label: context.tr('طلبات بانتظار قرارك', 'Orders waiting for you'),
            value: '${alerts.pendingOrders}',
            icon: Icons.pending_actions_outlined,
            color: alerts.pendingOrders > 0
                ? ShifaColors.warning
                : ShifaColors.success,
            onTap: () => _openTab(context, 1),
          ),
          StatTile(
            label: context.tr('وصفات للمراجعة', 'Prescriptions to review'),
            value: '${alerts.prescriptionsToReview}',
            icon: Icons.description_outlined,
            color: alerts.prescriptionsToReview > 0
                ? ShifaColors.warning
                : ShifaColors.success,
            onTap: () => _openTab(context, 1),
          ),
          StatTile(
            label: context.tr('تنبيهات تحتاج انتباهك', 'Items to look at'),
            value: '${alerts.alerts.length}',
            icon: Icons.notification_important_outlined,
            color: alerts.alerts.isEmpty
                ? ShifaColors.success
                : ShifaColors.error,
            onTap: () => _openTab(context, 2),
          ),
        ],
      ),
      AdminPanel(
        title: context.tr('تنبيهات المخزون', 'Stock alerts'),
        child: alerts.alerts.isEmpty
            ? Row(
                children: [
                  Icon(
                    Icons.check_circle_outline_rounded,
                    color: ShifaColors.success,
                  ),
                  const SizedBox(width: ShifaSpacing.sm),
                  Expanded(
                    child: Text(
                      context.tr(
                        'لا توجد تنبيهات. لتفعيل التنبيهات سجّل كمية وتاريخ انتهاء لأدويتك في تبويب المخزون.',
                        'No alerts. To get alerts, set a quantity and an expiry date for your medicines in the Stock tab.',
                      ),
                      style: TextStyle(
                        color: ShifaColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final alert in alerts.alerts)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      onTap: () => _openTab(context, 2),
                      leading: Icon(
                        alert.severity == 'urgent'
                            ? Icons.error_outline_rounded
                            : Icons.warning_amber_rounded,
                        color: alert.color,
                      ),
                      title: Text(
                        alert.message(context),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
      ),
    ],
  );
}

const _statusFilters = <String?>[
  null,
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

class _OrdersTab extends StatefulWidget {
  const _OrdersTab();

  @override
  State<_OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<_OrdersTab> {
  String? _status = 'pending';
  int _version = 0;
  final _search = TextEditingController();

  /// What the table shows now, for the export.
  List<OrderSummary> _shown = const [];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(OrderSummary order) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PharmacyOrderScreen(orderId: order.id),
      ),
    );
    if (mounted) setState(() => _version++);
  }

  String _fulfillment(OrderSummary order) => order.fulfillment == 'delivery'
      ? context.tr('توصيل', 'Delivery')
      : context.tr('استلام', 'Pickup');

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdminPageHeader(
        title: context.tr('طلبات صيدليتك', 'Your orders'),
        subtitle: context.tr(
          'اضغط على الطلب لمراجعة الوصفة وتغيير حالته.',
          'Open an order to review its prescription and move it forward.',
        ),
        actions: [
          ExportButton(
            fileName: 'shifa-orders',
            headers: [
              'ID',
              context.tr('الزبون', 'Customer'),
              context.tr('الحالة', 'Status'),
              context.tr('الاستلام', 'Fulfillment'),
              context.tr('المجموع', 'Total'),
              context.tr('التاريخ', 'Date'),
            ],
            rows: () => [
              for (final o in _shown)
                [
                  o.id,
                  o.customerName,
                  orderStatusLabel(context, o.status),
                  _fulfillment(o),
                  o.total,
                  formatDateTime(o.createdAt),
                ],
            ],
          ),
          IconButton(
            tooltip: context.tr('تحديث', 'Refresh'),
            onPressed: () => setState(() => _version++),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      Wrap(
        spacing: ShifaSpacing.xs,
        runSpacing: ShifaSpacing.xs,
        children: [
          for (final status in _statusFilters)
            ChoiceChip(
              label: Text(
                status == null
                    ? context.tr('الكل', 'All')
                    : orderStatusLabel(context, status),
              ),
              selected: _status == status,
              onSelected: (_) => setState(() {
                _status = status;
                _version++;
              }),
            ),
        ],
      ),
      const SizedBox(height: ShifaSpacing.sm),
      AdminSearchField(
        controller: _search,
        hint: context.tr(
          'ابحث برقم الطلب أو اسم الزبون',
          'Search by order number or customer',
        ),
        onChanged: () => setState(() {}),
      ),
      const SizedBox(height: ShifaSpacing.md),
      AsyncSection<List<OrderSummary>>(
        key: ValueKey('orders$_version'),
        load: () => PharmacyAdminApi.orders(status: _status),
        builder: (context, orders, reload) {
          final key = searchKey(_search.text);
          _shown = [
            for (final o in orders)
              if (key.isEmpty ||
                  searchKey('${o.id} ${o.customerName ?? ''}').contains(key))
                o,
          ];
          if (orders.isEmpty) {
            final filtered = _status != null;
            return EmptyState(
              icon: Icons.receipt_long_outlined,
              title: context.tr(
                'لا توجد طلبات في هذه القائمة.',
                'No orders in this list.',
              ),
              message: filtered
                  ? context.tr(
                      'جرّب حالة أخرى أو اعرض جميع الطلبات.',
                      'Try another status or view all orders.',
                    )
                  : context.tr(
                      'ستظهر هنا الطلبات الجديدة الخاصة بصيدليتك.',
                      'New orders for your pharmacy will appear here.',
                    ),
              actionLabel: filtered ? context.tr('عرض الكل', 'Show all') : null,
              onAction: filtered
                  ? () => setState(() {
                      _status = null;
                      _version++;
                    })
                  : null,
            );
          }
          if (_shown.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: ShifaSpacing.lg),
              child: Text(
                context.tr('لا نتائج لهذا البحث.', 'Nothing matches.'),
                textAlign: TextAlign.center,
                style: TextStyle(color: ShifaColors.textSecondary),
              ),
            );
          }
          return AdminTable<OrderSummary>(
            rows: _shown,
            onTap: _open,
            columns: [
              AdminColumn(
                context.tr('الطلب', 'Order'),
                flex: 4,
                sortBy: (o) => o.id,
                cell: (context, o) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(
                        'طلب رقم ${o.id} · ${o.customerName ?? ''}',
                        'Order #${o.id} · ${o.customerName ?? ''}',
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    if (o.pendingPrescriptions > 0)
                      Pill(
                        icon: Icons.description_outlined,
                        color: ShifaColors.warning,
                        label: context.tr(
                          'وصفة بانتظار المراجعة',
                          'Prescription to review',
                        ),
                      ),
                  ],
                ),
              ),
              AdminColumn(
                context.tr('التاريخ', 'Date'),
                flex: 3,
                sortBy: (o) => o.createdAt?.millisecondsSinceEpoch ?? 0,
                cell: (context, o) => Text(
                  formatDateTime(o.createdAt),
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
              AdminColumn(
                context.tr('الاستلام', 'Fulfillment'),
                flex: 3,
                cell: (context, o) => Text(
                  '${_fulfillment(o)} · ${context.tr('${o.itemCount} صنف', '${o.itemCount} item(s)')}',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
              AdminColumn(
                context.tr('المجموع', 'Total'),
                sortBy: (o) => o.total,
                cell: (context, o) => Text(
                  shekel(o.total),
                  style: TextStyle(
                    color: ShifaColors.primaryDark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              AdminColumn(
                context.tr('الحالة', 'Status'),
                flex: 3,
                cell: (context, o) => StatusChip(
                  label: orderStatusLabel(context, o.status),
                  color: orderStatusColor(o.status),
                ),
              ),
            ],
          );
        },
      ),
    ],
  );
}
