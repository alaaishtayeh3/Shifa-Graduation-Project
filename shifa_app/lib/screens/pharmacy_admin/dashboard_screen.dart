import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/admin_models.dart';
import '../../models/json_helpers.dart';
import '../../models/order.dart';
import '../../models/pharmacy_profile.dart';
import '../../services/admin_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin_widgets.dart';
import '../../widgets/common_widgets.dart';
import 'pharmacy_order_screen.dart';
import 'pharmacy_profile_tab.dart';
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
    ],
  );
}

class _OverviewData {
  const _OverviewData(this.profile, this.alerts, this.summary);

  final PharmacyProfile profile;
  final PharmacyAlerts alerts;
  final ReportSummary summary;
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab();

  Future<_OverviewData> _load() async {
    final results = await Future.wait<Object>([
      PharmacyAdminApi.profile(),
      PharmacyAdminApi.alerts(),
      PharmacyAdminApi.summary(lastDays(30)),
    ]);
    return _OverviewData(
      results[0] as PharmacyProfile,
      results[1] as PharmacyAlerts,
      results[2] as ReportSummary,
    );
  }

  @override
  Widget build(BuildContext context) => AsyncSection<_OverviewData>(
    load: _load,
    builder: (context, data, reload) {
      final alerts = data.alerts;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeading(
            title: data.profile.name,
            subtitle: data.profile.area,
            trailing: IconButton(
              tooltip: context.tr('تحديث', 'Refresh'),
              onPressed: reload,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              KpiCard(
                label: context.tr(
                  'طلبات بانتظار قرارك',
                  'Orders waiting for you',
                ),
                value: '${alerts.pendingOrders}',
                icon: Icons.pending_actions_outlined,
                color: alerts.pendingOrders > 0
                    ? const Color(0xFF9B5727)
                    : shifaDeepGreen,
              ),
              KpiCard(
                label: context.tr('وصفات للمراجعة', 'Prescriptions to review'),
                value: '${alerts.prescriptionsToReview}',
                icon: Icons.description_outlined,
                color: alerts.prescriptionsToReview > 0
                    ? const Color(0xFF9B5727)
                    : shifaDeepGreen,
              ),
              KpiCard(
                label: context.tr(
                  'إيراد آخر 30 يومًا',
                  'Revenue, last 30 days',
                ),
                value: shekel(data.summary.revenue),
                icon: Icons.payments_outlined,
              ),
              KpiCard(
                label: context.tr('طلبات مكتملة', 'Completed orders'),
                value: '${data.summary.completedOrders}',
                icon: Icons.check_circle_outline,
              ),
              KpiCard(
                label: context.tr('التقييم', 'Rating'),
                value: data.profile.averageRating == null
                    ? '—'
                    : '${data.profile.averageRating!.toStringAsFixed(1)} (${data.profile.ratingCount})',
                icon: Icons.star_outline_rounded,
              ),
            ],
          ),
          BlockTitle(context.tr('تنبيهات المخزون', 'Stock alerts')),
          if (alerts.alerts.isEmpty)
            SectionCard(
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline, color: shifaGreen),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.tr(
                        'لا توجد تنبيهات. لتفعيل التنبيهات سجّل كمية وتاريخ انتهاء لأدويتك في تبويب المخزون.',
                        'No alerts. To get alerts, set a quantity and an expiry date for your medicines in the Stock tab.',
                      ),
                      style: const TextStyle(color: shifaMuted, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
          for (final alert in alerts.alerts)
            SectionCard(
              margin: const EdgeInsets.only(bottom: 8),
              color: alert.color.withValues(alpha: 0.07),
              borderColor: alert.color.withValues(alpha: 0.3),
              child: Row(
                children: [
                  Icon(
                    alert.severity == 'urgent'
                        ? Icons.error_outline_rounded
                        : Icons.warning_amber_rounded,
                    color: alert.color,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      alert.message(context),
                      style: TextStyle(
                        color: alert.color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    },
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

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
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
      const SizedBox(height: 14),
      AsyncSection<List<OrderSummary>>(
        key: ValueKey('orders$_version'),
        load: () => PharmacyAdminApi.orders(status: _status),
        builder: (context, orders, reload) {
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
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final order in orders)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              PharmacyOrderScreen(orderId: order.id),
                        ),
                      );
                      if (mounted) setState(() => _version++);
                    },
                    child: SectionCard(
                      margin: EdgeInsets.zero,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  context.tr(
                                    'طلب رقم ${order.id} · ${order.customerName ?? ''}',
                                    'Order #${order.id} · ${order.customerName ?? ''}',
                                  ),
                                  style: const TextStyle(
                                    color: shifaInk,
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
                          const SizedBox(height: 6),
                          Text(
                            '${order.fulfillment == 'delivery' ? context.tr('توصيل', 'Delivery') : context.tr('استلام', 'Pickup')}'
                            ' · ${context.tr('${order.itemCount} صنف', '${order.itemCount} item(s)')}'
                            ' · ${formatDateTime(order.createdAt)}',
                            style: const TextStyle(
                              color: shifaMuted,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Text(
                                shekel(order.total),
                                style: const TextStyle(
                                  color: shifaDeepGreen,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 12),
                              if (order.pendingPrescriptions > 0)
                                StatusChip(
                                  label: context.tr(
                                    'وصفة بانتظار المراجعة',
                                    'Prescription to review',
                                  ),
                                  color: const Color(0xFF9B5727),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );
}
