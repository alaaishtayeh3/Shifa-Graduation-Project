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
            PageHeading(
              title: profile.name,
              subtitle: profile.area,
              trailing: IconButton(
                tooltip: context.tr('تحديث', 'Refresh'),
                onPressed: () => setState(() => _version++),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ),
            Wrap(
              spacing: ShifaSpacing.sm,
              runSpacing: ShifaSpacing.sm,
              children: [
                KpiCard(
                  label: context.tr('التقييم', 'Rating'),
                  value: profile.averageRating == null
                      ? '—'
                      : '${profile.averageRating!.toStringAsFixed(1)} (${profile.ratingCount})',
                  icon: Icons.star_outline_rounded,
                ),
              ],
            ),
          ],
        ),
      ),
      AsyncSection<PharmacyAlerts>(
        key: ValueKey('overview-alerts-$_version'),
        load: PharmacyAdminApi.alerts,
        builder: (context, alerts, _) => _PharmacyAlertsSection(alerts: alerts),
      ),
      AsyncSection<ReportSummary>(
        key: ValueKey('overview-summary-$_version'),
        load: () => PharmacyAdminApi.summary(lastDays(30)),
        builder: (context, summary, _) => Wrap(
          spacing: ShifaSpacing.sm,
          runSpacing: ShifaSpacing.sm,
          children: [
            KpiCard(
              label: context.tr('إيراد آخر 30 يومًا', 'Revenue, last 30 days'),
              value: shekel(summary.revenue),
              icon: Icons.payments_outlined,
            ),
            KpiCard(
              label: context.tr('طلبات مكتملة', 'Completed orders'),
              value: '${summary.completedOrders}',
              icon: Icons.check_circle_outline,
            ),
          ],
        ),
      ),
    ],
  );
}

class _PharmacyAlertsSection extends StatelessWidget {
  const _PharmacyAlertsSection({required this.alerts});

  final PharmacyAlerts alerts;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      BlockTitle(context.tr('تنبيهات المخزون', 'Stock alerts')),
      Wrap(
        spacing: ShifaSpacing.sm,
        runSpacing: ShifaSpacing.sm,
        children: [
          KpiCard(
            label: context.tr('طلبات بانتظار قرارك', 'Orders waiting for you'),
            value: '${alerts.pendingOrders}',
            icon: Icons.pending_actions_outlined,
            color: alerts.pendingOrders > 0
                ? ShifaColors.warning
                : ShifaColors.success,
          ),
          KpiCard(
            label: context.tr('وصفات للمراجعة', 'Prescriptions to review'),
            value: '${alerts.prescriptionsToReview}',
            icon: Icons.description_outlined,
            color: alerts.prescriptionsToReview > 0
                ? ShifaColors.warning
                : ShifaColors.success,
          ),
        ],
      ),
      if (alerts.alerts.isEmpty)
        SectionCard(
          color: ShifaColors.successContainer,
          borderColor: ShifaColors.border,
          child: Row(
            children: [
              const Icon(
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
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: ShifaColors.textSecondary, height: 1.5),
                ),
              ),
            ],
          ),
        ),
      for (final alert in alerts.alerts)
        SectionCard(
          margin: const EdgeInsetsDirectional.only(bottom: ShifaSpacing.sm),
          color: alert.severity == 'urgent'
              ? ShifaColors.errorContainer
              : ShifaColors.warningContainer,
          borderColor: alert.severity == 'urgent'
              ? ShifaColors.error.withValues(alpha: 0.24)
              : ShifaColors.warning.withValues(alpha: 0.24),
          child: Row(
            children: [
              Icon(
                alert.severity == 'urgent'
                    ? Icons.error_outline_rounded
                    : Icons.warning_amber_rounded,
                color: alert.color,
              ),
              const SizedBox(width: ShifaSpacing.sm),
              Expanded(
                child: Text(
                  alert.message(context),
                  style: TextStyle(
                    color: alert.severity == 'urgent'
                        ? ShifaColors.error
                        : ShifaColors.warning,
                    fontWeight: FontWeight.w700,
                  ),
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

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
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
      const SizedBox(height: ShifaSpacing.md),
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
                  padding: const EdgeInsetsDirectional.only(
                    bottom: ShifaSpacing.sm,
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(ShifaRadii.card),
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
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(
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
                          const SizedBox(height: ShifaSpacing.xs),
                          Text(
                            '${order.fulfillment == 'delivery' ? context.tr('توصيل', 'Delivery') : context.tr('استلام', 'Pickup')}'
                            ' · ${context.tr('${order.itemCount} صنف', '${order.itemCount} item(s)')}'
                            ' · ${formatDateTime(order.createdAt)}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: ShifaColors.textSecondary),
                          ),
                          const SizedBox(height: ShifaSpacing.xs),
                          Row(
                            children: [
                              Text(
                                shekel(order.total),
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      color: ShifaColors.primaryDark,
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
                                  color: ShifaColors.warning,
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
