import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/admin_models.dart';
import '../../models/donation_record.dart';
import '../../models/json_helpers.dart';
import '../../models/order.dart';
import '../../services/admin_api.dart';
import '../../services/auth_session.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin/admin_charts.dart';
import '../../widgets/admin/admin_ui.dart';
import '../../widgets/common_widgets.dart';
import 'admin_sections.dart';

typedef _Period = ({
  ReportSummary now,
  ReportSummary before,
  List<SalesDay> days,
  List<TopPharmacy> pharmacies,
  List<TopMedicine> medicines,
});

typedef _Directory = ({List<AdminUser> users, List<AdminPharmacy> pharmacies});

ReportRange _previous(int days) {
  final to = DateTime.now().subtract(Duration(days: days));
  final from = to.subtract(Duration(days: days - 1));
  return (from: apiDate(from), to: apiDate(to));
}

/// How much [now] moved from [before], or null when there is nothing to compare.
double? _change(num now, num before) =>
    before == 0 ? null : (now - before) / before;

Future<_Period> _loadPeriod(int days) async {
  final range = lastDays(days);
  final results = await Future.wait<Object>([
    PlatformAdminApi.summary(range),
    PlatformAdminApi.summary(_previous(days)),
    PlatformAdminApi.salesByDay(range),
    PlatformAdminApi.topPharmacies(range, limit: 5),
    PlatformAdminApi.topMedicines(range, limit: 5),
  ]);
  return (
    now: results[0] as ReportSummary,
    before: results[1] as ReportSummary,
    days: results[2] as List<SalesDay>,
    pharmacies: results[3] as List<TopPharmacy>,
    medicines: results[4] as List<TopMedicine>,
  );
}

Future<_Directory> _loadDirectory() async {
  final results = await Future.wait<Object>([
    PlatformAdminApi.users(),
    PlatformAdminApi.pharmacies(),
  ]);
  return (
    users: results[0] as List<AdminUser>,
    pharmacies: results[1] as List<AdminPharmacy>,
  );
}

/// The platform administrator's landing page. Every figure on it comes from the
/// server.
class PlatformAdminDashboardHome extends StatefulWidget {
  const PlatformAdminDashboardHome({super.key});

  @override
  State<PlatformAdminDashboardHome> createState() =>
      _PlatformAdminDashboardHomeState();
}

class _PlatformAdminDashboardHomeState
    extends State<PlatformAdminDashboardHome> {
  int _days = 30;
  int _version = 0;
  bool _chartOrders = false;

  @override
  Widget build(BuildContext context) {
    final name = AuthSession.instance.user?.name.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminPageHeader(
          title: context.tr('نظرة عامة على المنصة', 'Platform overview'),
          subtitle: name.isEmpty
              ? context.tr('مرحبًا بك في شفاء', 'Welcome to Shifa')
              : context.tr('مرحبًا، $name', 'Welcome back, $name'),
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
            IconButton.outlined(
              tooltip: context.tr('تحديث البيانات', 'Refresh data'),
              onPressed: () => setState(() => _version++),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        AsyncSection<PlatformStats>(
          key: ValueKey('stats-$_version'),
          load: PlatformAdminApi.stats,
          builder: (context, stats, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _totals(context, stats),
              AsyncSection<_Period>(
                key: ValueKey('period-$_days-$_version'),
                load: () => _loadPeriod(_days),
                builder: (context, period, _) => _performance(context, period),
              ),
              AsyncSection<_Directory>(
                key: ValueKey('directory-$_version'),
                load: _loadDirectory,
                builder: (context, directory, _) =>
                    _people(context, stats, directory),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _totals(BuildContext context, PlatformStats stats) {
    Widget tile(
      String label,
      int value,
      IconData icon,
      AdminSection section, {
      Color color = ShifaColors.primary,
    }) => StatTile(
      label: label,
      value: '$value',
      icon: icon,
      color: color,
      onTap: () => openAdminSection(context, section),
    );

    return AdminTileGrid(
      minWidth: 170,
      children: [
        tile(
          context.tr('إجمالي المستخدمين', 'Total users'),
          stats.users,
          Icons.people_outline_rounded,
          AdminSection.users,
          color: ShifaColors.info,
        ),
        tile(
          context.tr('الصيدليات المسجلة', 'Registered pharmacies'),
          stats.pharmacies,
          Icons.local_pharmacy_outlined,
          AdminSection.pharmacies,
        ),
        tile(
          context.tr('أدوية في الكتالوج', 'Catalog medicines'),
          stats.medicines,
          Icons.medication_outlined,
          AdminSection.medicines,
        ),
        tile(
          context.tr('العروض المتوفرة', 'Available offers'),
          stats.availableOffers,
          Icons.sell_outlined,
          AdminSection.medicines,
          color: ShifaColors.warning,
        ),
        tile(
          context.tr('كل الطلبات', 'All orders'),
          stats.orders,
          Icons.receipt_long_outlined,
          AdminSection.orders,
          color: ShifaColors.info,
        ),
        tile(
          context.tr('تبرعات للمراجعة', 'Donations to review'),
          stats.donationsToReview,
          Icons.volunteer_activism_outlined,
          AdminSection.donations,
          color: stats.donationsToReview > 0
              ? ShifaColors.warning
              : ShifaColors.success,
        ),
        tile(
          context.tr('التقييمات المكتوبة', 'Ratings written'),
          stats.ratings,
          Icons.star_outline_rounded,
          AdminSection.reviews,
          color: ShifaColors.rating,
        ),
      ],
    );
  }

  Widget _performance(BuildContext context, _Period period) {
    final now = period.now;
    final before = period.before;
    final versus = context.tr(
      'مقارنة بالفترة السابقة',
      'against the previous period',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminTileGrid(
          children: [
            StatTile(
              label: context.tr('إيراد الفترة', 'Revenue in period'),
              value: shekel(now.revenue),
              icon: Icons.payments_outlined,
              change: _change(now.revenue, before.revenue),
              hint: versus,
            ),
            StatTile(
              label: context.tr('طلبات الفترة', 'Orders in period'),
              value: '${now.totalOrders}',
              icon: Icons.shopping_bag_outlined,
              change: _change(now.totalOrders, before.totalOrders),
              hint: versus,
            ),
            StatTile(
              label: context.tr('مستخدمون جدد', 'New users'),
              value: '${now.platform?.usersNew ?? 0}',
              icon: Icons.person_add_alt_outlined,
              color: ShifaColors.info,
              change: _change(
                now.platform?.usersNew ?? 0,
                before.platform?.usersNew ?? 0,
              ),
              hint: versus,
            ),
            StatTile(
              label: context.tr('إلغاء ورفض', 'Cancelled or rejected'),
              value: '${(now.cancellationRate * 100).round()}%',
              icon: Icons.cancel_outlined,
              color: ShifaColors.error,
              hint: context.tr(
                'الفترة السابقة: ${leftToRight('${(before.cancellationRate * 100).round()}%')}',
                'Previous period: ${(before.cancellationRate * 100).round()}%',
              ),
            ),
          ],
        ),
        AdminColumns(
          flex: const [2, 1],
          children: [
            AdminPanel(
              title: _chartOrders
                  ? context.tr('الطلبات اليومية', 'Orders per day')
                  : context.tr('الإيراد اليومي (₪)', 'Revenue per day (₪)'),
              actions: [
                FilterChips<bool>(
                  options: {
                    false: context.tr('الإيراد', 'Revenue'),
                    true: context.tr('الطلبات', 'Orders'),
                  },
                  selected: _chartOrders,
                  onSelected: (value) => setState(() => _chartOrders = value),
                ),
              ],
              child: TimeColumnChart(
                emptyText: context.tr(
                  'لا توجد بيانات في هذه الفترة.',
                  'No data in this period.',
                ),
                points: [
                  for (final day in period.days)
                    (
                      label: day.date.length == 10
                          ? day.date.substring(5)
                          : day.date,
                      value: _chartOrders ? day.orders.toDouble() : day.revenue,
                      detail: _chartOrders
                          ? context.tr(
                              '${day.orders} طلب',
                              '${day.orders} orders',
                            )
                          : shekel(day.revenue),
                    ),
                ],
              ),
            ),
            AdminPanel(
              title: context.tr('الطلبات حسب الحالة', 'Orders by status'),
              child: RankBars(
                emptyText: context.tr(
                  'لا توجد طلبات في هذه الفترة.',
                  'No orders in this period.',
                ),
                items: [
                  for (final entry in now.byStatus.entries)
                    if (entry.value > 0)
                      (
                        label: orderStatusLabel(context, entry.key),
                        value: entry.value.toDouble(),
                        display: '${entry.value}',
                      ),
                ],
              ),
            ),
          ],
        ),
        AdminColumns(
          children: [
            AdminPanel(
              title: context.tr('أفضل الصيدليات مبيعًا', 'Top pharmacies'),
              child: RankBars(
                emptyText: context.tr(
                  'لا توجد مبيعات مكتملة بعد.',
                  'No completed sales yet.',
                ),
                items: [
                  for (final p in period.pharmacies)
                    if (p.revenue > 0)
                      (
                        label: p.name,
                        value: p.revenue,
                        display: shekel(p.revenue),
                      ),
                ],
              ),
            ),
            AdminPanel(
              title: context.tr('الأدوية الأكثر طلبًا', 'Top medicines'),
              child: RankBars(
                emptyText: context.tr(
                  'لا توجد مبيعات مكتملة بعد.',
                  'No completed sales yet.',
                ),
                items: [
                  for (final m in period.medicines)
                    (
                      label: m.name,
                      value: m.units.toDouble(),
                      display: context.tr(
                        '${m.units} وحدة',
                        '${m.units} units',
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _people(
    BuildContext context,
    PlatformStats stats,
    _Directory directory,
  ) {
    final unmanaged = directory.pharmacies
        .where((p) => p.adminUserId == null)
        .length;
    int role(String name) =>
        directory.users.where((u) => u.role == name).length;
    final areas = <String, int>{};
    for (final p in directory.pharmacies) {
      areas.update(p.area, (n) => n + 1, ifAbsent: () => 1);
    }
    final topAreas = areas.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final newest = [...directory.users]..sort((a, b) => b.id.compareTo(a.id));

    final attention = <(IconData, String, AdminSection)>[
      if (stats.pendingApplications > 0)
        (
          Icons.verified_outlined,
          context.tr(
            'طلبات انضمام صيدليات: ${stats.pendingApplications}',
            'Pharmacy applications: ${stats.pendingApplications}',
          ),
          AdminSection.verification,
        ),
      if (stats.openComplaints > 0)
        (
          Icons.support_agent_rounded,
          context.tr(
            'شكاوى غير مغلقة: ${stats.openComplaints}',
            'Open complaints: ${stats.openComplaints}',
          ),
          AdminSection.complaints,
        ),
      if (stats.donationsToReview > 0)
        (
          Icons.volunteer_activism_outlined,
          context.tr(
            'تبرعات بانتظار المراجعة: ${stats.donationsToReview}',
            'Donations waiting for review: ${stats.donationsToReview}',
          ),
          AdminSection.donations,
        ),
      if (unmanaged > 0)
        (
          Icons.person_off_outlined,
          context.tr(
            'صيدليات لم يُعيَّن لها مدير: $unmanaged',
            'Pharmacies without a manager: $unmanaged',
          ),
          AdminSection.pharmacies,
        ),
      if (stats.availableOffers == 0)
        (
          Icons.sell_outlined,
          context.tr(
            'لا توجد أسعار أدوية بعد، فلا يستطيع المرضى الطلب.',
            'No medicine has a price yet, so patients cannot order.',
          ),
          AdminSection.medicines,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminColumns(
          children: [
            AdminPanel(
              title: context.tr('بحاجة إلى انتباهك', 'Needs your attention'),
              child: attention.isEmpty
                  ? ListTile(
                      leading: Icon(
                        Icons.check_circle_outline_rounded,
                        color: ShifaColors.success,
                      ),
                      title: Text(
                        context.tr(
                          'لا شيء ينتظرك الآن.',
                          'Nothing is waiting.',
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        for (final (icon, text, section) in attention)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(icon, color: ShifaColors.warning),
                            title: Text(text),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => openAdminSection(context, section),
                          ),
                      ],
                    ),
            ),
            AdminPanel(
              title: context.tr('الحسابات حسب النوع', 'Accounts by type'),
              child: SegmentBar(
                emptyText: context.tr('لا يوجد مستخدمون.', 'No users.'),
                parts: [
                  (
                    label: context.tr('المرضى', 'Patients'),
                    value: role('patient'),
                  ),
                  (
                    label: context.tr('مدراء الصيدليات', 'Pharmacy managers'),
                    value: role('pharmacy_admin'),
                  ),
                  (
                    label: context.tr('مشرفو النظام', 'Administrators'),
                    value: role('platform_admin'),
                  ),
                ],
              ),
            ),
            AdminPanel(
              title: context.tr('الصيدليات حسب المنطقة', 'Pharmacies by area'),
              child: RankBars(
                emptyText: context.tr('لا توجد صيدليات.', 'No pharmacies.'),
                items: [
                  for (final area in topAreas.take(5))
                    (
                      label: area.key,
                      value: area.value.toDouble(),
                      display: '${area.value}',
                    ),
                ],
              ),
            ),
          ],
        ),
        AdminColumns(
          children: [
            AdminPanel(
              title: context.tr('أحدث الحسابات', 'Newest accounts'),
              actions: [
                TextButton(
                  onPressed: () =>
                      openAdminSection(context, AdminSection.users),
                  child: Text(context.tr('عرض الكل', 'View all')),
                ),
              ],
              child: Column(
                children: [
                  for (final user in newest.take(5))
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: InitialsAvatar(user.name),
                      title: Text(user.name),
                      subtitle: Text(user.email),
                      trailing: Text(
                        formatDate(user.createdAt),
                        style: TextStyle(
                          color: ShifaColors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            AdminPanel(
              title: context.tr('أحدث التبرعات', 'Latest donations'),
              actions: [
                TextButton(
                  onPressed: () =>
                      openAdminSection(context, AdminSection.donations),
                  child: Text(context.tr('عرض الكل', 'View all')),
                ),
              ],
              child: AsyncSection<List<DonationRecord>>(
                load: DonationReviewApi.queue,
                builder: (context, donations, _) {
                  if (donations.isEmpty) {
                    return Text(
                      context.tr('لا توجد تبرعات بعد.', 'No donations yet.'),
                      style: TextStyle(color: ShifaColors.textSecondary),
                    );
                  }
                  return Column(
                    children: [
                      // The queue arrives oldest first.
                      for (final d in donations.reversed.take(5))
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(d.medicineName),
                          subtitle: Text(d.approximateArea),
                          trailing: Pill(
                            label: donationStatusLabel(context, d.status),
                            color: donationStatusColor(d.status),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}
