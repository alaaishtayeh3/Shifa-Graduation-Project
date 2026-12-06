import 'package:flutter/material.dart';

import '../../data/platform_dashboard_preview_data.dart';
import '../../l10n/app_locale.dart';
import '../../models/admin_models.dart';
import '../../services/admin_api.dart';
import '../../services/auth_session.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';

/// The platform admin's landing tab. Live values come from existing platform APIs;
/// activity and order samples are explicitly identified as presentation previews.
class PlatformAdminDashboardHome extends StatelessWidget {
  const PlatformAdminDashboardHome({super.key});

  static const _sectionIndexes = <String, int>{
    'users': 1,
    'pharmacies': 2,
    'reports': 3,
    'donations': 4,
    'reviews': 5,
  };

  void _openSection(BuildContext context, String section) {
    DefaultTabController.of(context).animateTo(_sectionIndexes[section]!);
  }

  @override
  Widget build(BuildContext context) => AsyncSection<PlatformStats>(
    load: PlatformAdminApi.stats,
    builder: (context, stats, reload) {
      final name = AuthSession.instance.user?.name;
      final greeting = name == null || name.trim().isEmpty
          ? context.tr('مرحبًا بك في شفاء', 'Welcome to Shifa')
          : context.tr('مرحبًا، $name', 'Welcome back, $name');

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _WelcomePanel(
            greeting: greeting,
            onRefresh: reload,
            onReports: () => _openSection(context, 'reports'),
          ),
          const SizedBox(height: ShifaSpacing.xl),
          _QuickActions(
            onOpenSection: (section) => _openSection(context, section),
          ),
          const SizedBox(height: ShifaSpacing.xxl),
          _SectionHeading(
            title: context.tr('ملخص المنصة', 'Platform at a glance'),
            subtitle: context.tr(
              'إحصاءات مباشرة من بيانات المنصة الحالية.',
              'Live totals from the platform data currently available.',
            ),
            trailing: const _LiveBadge(),
          ),
          const SizedBox(height: ShifaSpacing.md),
          _StatsGrid(stats: stats),
          const SizedBox(height: ShifaSpacing.xxl),
          LayoutBuilder(
            builder: (context, constraints) {
              final activity = _PreviewPanel(
                title: context.tr('النشاط الأخير', 'Recent activity'),
                icon: Icons.bolt_rounded,
                child: const _ActivityPreviewList(),
              );
              final orders = _PreviewPanel(
                title: context.tr('الطلبات الأخيرة', 'Recent orders'),
                icon: Icons.receipt_long_outlined,
                child: const _OrderPreviewList(),
              );
              if (constraints.maxWidth < 920) {
                return Column(
                  children: [
                    activity,
                    const SizedBox(height: ShifaSpacing.md),
                    orders,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: activity),
                  const SizedBox(width: ShifaSpacing.md),
                  Expanded(flex: 7, child: orders),
                ],
              );
            },
          ),
          const SizedBox(height: ShifaSpacing.xxl),
          _SectionHeading(
            title: context.tr('نظرة على الصيدليات', 'Pharmacy overview'),
            subtitle: context.tr(
              'الصيدليات المسجلة وحالة تعيين المدير.',
              'Registered pharmacies and their manager assignments.',
            ),
            trailing: TextButton.icon(
              onPressed: () => _openSection(context, 'pharmacies'),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(context.tr('عرض الكل', 'View all')),
            ),
          ),
          const SizedBox(height: ShifaSpacing.md),
          AsyncSection<List<AdminPharmacy>>(
            load: PlatformAdminApi.pharmacies,
            builder: (context, pharmacies, _) =>
                _PharmacyOverview(pharmacies: pharmacies),
          ),
          const SizedBox(height: ShifaSpacing.xl),
        ],
      );
    },
  );
}

class _WelcomePanel extends StatelessWidget {
  const _WelcomePanel({
    required this.greeting,
    required this.onRefresh,
    required this.onReports,
  });

  final String greeting;
  final Future<void> Function() onRefresh;
  final VoidCallback onReports;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(ShifaSpacing.xl),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [ShifaColors.primaryDark, ShifaColors.primary],
        begin: AlignmentDirectional.topStart,
        end: AlignmentDirectional.bottomEnd,
      ),
      borderRadius: BorderRadius.circular(ShifaRadii.panel),
    ),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < ShifaBreakpoints.compact;
        final text = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.health_and_safety_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: ShifaSpacing.xs),
                Text(
                  context.tr('شفاء · إدارة المنصة', 'SHIFA · PLATFORM ADMIN'),
                  style: const TextStyle(
                    color: Color(0xD9FFFFFF),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
            const SizedBox(height: ShifaSpacing.md),
            Text(
              greeting,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: ShifaSpacing.xs),
            Text(
              context.tr(
                'تابع أداء المنصة وأدر خدمات شفاء من مكان واحد.',
                'Monitor platform activity and manage Shifa services from one place.',
              ),
              style: const TextStyle(color: Color(0xE6FFFFFF), height: 1.5),
            ),
          ],
        );
        final actions = Wrap(
          spacing: ShifaSpacing.xs,
          runSpacing: ShifaSpacing.xs,
          children: [
            FilledButton.tonalIcon(
              onPressed: onReports,
              icon: const Icon(Icons.bar_chart_rounded),
              label: Text(context.tr('التقارير', 'Reports')),
              style: FilledButton.styleFrom(
                foregroundColor: ShifaColors.primaryDark,
                backgroundColor: Colors.white,
              ),
            ),
            IconButton.filledTonal(
              tooltip: context.tr('تحديث البيانات', 'Refresh data'),
              onPressed: onRefresh,
              style: IconButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: const Color(0x24FFFFFF),
              ),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        );
        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              text,
              const SizedBox(height: ShifaSpacing.lg),
              actions,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: text),
            const SizedBox(width: ShifaSpacing.lg),
            actions,
          ],
        );
      },
    ),
  );
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.onOpenSection});

  final ValueChanged<String> onOpenSection;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: ShifaSpacing.sm,
    runSpacing: ShifaSpacing.sm,
    children: [
      _QuickAction(
        label: context.tr('المستخدمون', 'Users'),
        icon: Icons.people_outline_rounded,
        onTap: () => onOpenSection('users'),
      ),
      _QuickAction(
        label: context.tr('الصيدليات', 'Pharmacies'),
        icon: Icons.local_pharmacy_outlined,
        onTap: () => onOpenSection('pharmacies'),
      ),
      _QuickAction(
        label: context.tr('التقارير', 'Reports'),
        icon: Icons.bar_chart_rounded,
        onTap: () => onOpenSection('reports'),
      ),
      _QuickAction(
        label: context.tr('مراجعة التبرعات', 'Review donations'),
        icon: Icons.volunteer_activism_outlined,
        onTap: () => onOpenSection('donations'),
      ),
      _QuickAction(
        label: context.tr('التقييمات', 'Reviews'),
        icon: Icons.star_outline_rounded,
        onTap: () => onOpenSection('reviews'),
      ),
    ],
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onTap,
    icon: Icon(icon, size: 18),
    label: Text(label),
    style: OutlinedButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: ShifaColors.textPrimary,
      side: const BorderSide(color: ShifaColors.border),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) =>
      PageHeading(title: title, subtitle: subtitle, trailing: trailing);
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats});

  final PlatformStats stats;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth < 360
          ? 1
          : constraints.maxWidth < 600
          ? 2
          : 3;
      return GridView.count(
        crossAxisCount: columns,
        mainAxisSpacing: ShifaSpacing.sm,
        crossAxisSpacing: ShifaSpacing.sm,
        mainAxisExtent: 132,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          _StatCard(
            label: context.tr('إجمالي المستخدمين', 'Total users'),
            value: '${stats.users}',
            icon: Icons.people_outline_rounded,
            color: ShifaColors.info,
          ),
          _PatientsStatCard(),
          _StatCard(
            label: context.tr('الصيدليات', 'Pharmacies'),
            value: '${stats.pharmacies}',
            icon: Icons.local_pharmacy_outlined,
            color: ShifaColors.primary,
          ),
          const _ActivePharmaciesStatCard(),
          _StatCard(
            label: context.tr('الطلبات', 'Orders'),
            value: '${stats.orders}',
            icon: Icons.receipt_long_outlined,
            color: const Color(0xFF6750A4),
          ),
          _StatCard(
            label: context.tr('أدوية في الكتالوج', 'Catalog medicines'),
            value: '${stats.medicines}',
            icon: Icons.medication_outlined,
            color: const Color(0xFF357C77),
          ),
          _StatCard(
            label: context.tr('العروض المتوفرة', 'Available offers'),
            value: '${stats.availableOffers}',
            icon: Icons.sell_outlined,
            color: const Color(0xFFB36B28),
          ),
          _StatCard(
            label: context.tr('تبرعات للمراجعة', 'Donations to review'),
            value: '${stats.donationsToReview}',
            icon: Icons.volunteer_activism_outlined,
            color: stats.donationsToReview > 0
                ? ShifaColors.warning
                : ShifaColors.success,
            highlighted: stats.donationsToReview > 0,
          ),
          _StatCard(
            label: context.tr('التقييمات', 'Reviews'),
            value: '${stats.ratings}',
            icon: Icons.star_outline_rounded,
            color: ShifaColors.rating,
          ),
        ],
      );
    },
  );
}

class _PatientsStatCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) => AsyncSection<List<AdminUser>>(
    load: PlatformAdminApi.users,
    builder: (context, users, _) => _StatCard(
      label: context.tr('المرضى', 'Patients'),
      value: '${users.where((user) => user.role == 'patient').length}',
      icon: Icons.personal_injury_outlined,
      color: const Color(0xFF3B7D9A),
    ),
    errorBuilder: (context, error, retry) => _StatCard(
      label: context.tr('المرضى', 'Patients'),
      value: '—',
      icon: Icons.personal_injury_outlined,
      color: ShifaColors.textSecondary,
      onRetry: retry,
      tooltip: context.tr(
        'تعذر تحميل عدد المرضى',
        'Could not load patient count',
      ),
    ),
  );
}

class _ActivePharmaciesStatCard extends StatelessWidget {
  const _ActivePharmaciesStatCard();

  @override
  Widget build(BuildContext context) => AsyncSection<ReportSummary>(
    load: () => PlatformAdminApi.summary(lastDays(30)),
    builder: (context, summary, _) => _StatCard(
      label: context.tr(
        'الصيدليات النشطة (آخر 30 يومًا)',
        'Active pharmacies (30d)',
      ),
      value: '${summary.platform?.pharmaciesActive ?? 0}',
      icon: Icons.local_pharmacy_rounded,
      color: ShifaColors.primaryDark,
      tooltip: context.tr(
        'صيدليات لديها طلب مكتمل خلال آخر 30 يومًا',
        'Pharmacies with completed orders in the last 30 days',
      ),
    ),
    errorBuilder: (context, error, retry) => _StatCard(
      label: context.tr(
        'الصيدليات النشطة (آخر 30 يومًا)',
        'Active pharmacies (30d)',
      ),
      value: '—',
      icon: Icons.local_pharmacy_rounded,
      color: ShifaColors.textSecondary,
      onRetry: retry,
      tooltip: context.tr(
        'تعذر تحميل عدد الصيدليات النشطة',
        'Could not load active pharmacies',
      ),
    ),
  );
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsetsDirectional.fromSTEB(10, 5, 10, 5),
    decoration: BoxDecoration(
      color: ShifaColors.successContainer,
      borderRadius: BorderRadius.circular(ShifaRadii.pill),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.circle, size: 8, color: ShifaColors.success),
        const SizedBox(width: ShifaSpacing.xs),
        Text(
          context.tr('بيانات مباشرة', 'LIVE DATA'),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: ShifaColors.success,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.highlighted = false,
    this.onRetry,
    this.tooltip,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool highlighted;
  final Future<void> Function()? onRetry;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => Material(
    color: highlighted ? ShifaColors.warningContainer : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ShifaRadii.card),
      side: BorderSide(
        color: highlighted
            ? ShifaColors.warning.withValues(alpha: 0.25)
            : ShifaColors.border,
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.all(ShifaSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(ShifaRadii.small),
                ),
                child: Icon(icon, color: color, size: 19),
              ),
              const Spacer(),
              if (onRetry case final retry?)
                IconButton(
                  tooltip: tooltip,
                  onPressed: retry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: ShifaColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: ShifaSpacing.xs),
              Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: ShifaColors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _PreviewPanel extends StatelessWidget {
  const _PreviewPanel({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => SectionCard(
    margin: EdgeInsets.zero,
    padding: const EdgeInsets.all(ShifaSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, color: ShifaColors.primary),
            const SizedBox(width: ShifaSpacing.xs),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: ShifaColors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            _DemoBadge(),
          ],
        ),
        const SizedBox(height: ShifaSpacing.sm),
        Container(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 10, 8),
          decoration: BoxDecoration(
            color: ShifaColors.warningContainer,
            borderRadius: BorderRadius.circular(ShifaRadii.control),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 17,
                color: ShifaColors.warning,
              ),
              const SizedBox(width: ShifaSpacing.xs),
              Expanded(
                child: Text(
                  context.tr(
                    'بيانات توضيحية فقط؛ لا تمثل نشاطًا مباشرًا.',
                    'Illustrative sample only; this is not live platform activity.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: ShifaColors.warning,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: ShifaSpacing.md),
        child,
      ],
    ),
  );
}

class _DemoBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsetsDirectional.fromSTEB(9, 4, 9, 4),
    decoration: BoxDecoration(
      color: ShifaColors.warningContainer,
      borderRadius: BorderRadius.circular(ShifaRadii.pill),
    ),
    child: Text(
      context.tr('عينة', 'SAMPLE'),
      style: const TextStyle(
        color: ShifaColors.warning,
        fontSize: 10,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _ActivityPreviewList extends StatelessWidget {
  const _ActivityPreviewList();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var index = 0; index < platformActivityPreview.length; index++) ...[
        if (index > 0) const Divider(height: ShifaSpacing.lg),
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: ShifaColors.primaryContainer,
                borderRadius: BorderRadius.circular(ShifaRadii.control),
              ),
              child: Icon(
                platformActivityPreview[index].icon,
                color: ShifaColors.primaryDark,
                size: 19,
              ),
            ),
            const SizedBox(width: ShifaSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(
                      platformActivityPreview[index].titleAr,
                      platformActivityPreview[index].titleEn,
                    ),
                    style: const TextStyle(
                      color: ShifaColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    context.tr(
                      platformActivityPreview[index].detailAr,
                      platformActivityPreview[index].detailEn,
                    ),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: ShifaColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    ],
  );
}

class _OrderPreviewList extends StatelessWidget {
  const _OrderPreviewList();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var index = 0; index < platformOrderPreview.length; index++) ...[
        if (index > 0) const Divider(height: ShifaSpacing.lg),
        _OrderPreviewRow(order: platformOrderPreview[index]),
      ],
    ],
  );
}

class _OrderPreviewRow extends StatelessWidget {
  const _OrderPreviewRow({required this.order});

  final PlatformOrderPreview order;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: ShifaColors.selectedSurface,
          borderRadius: BorderRadius.circular(ShifaRadii.small),
        ),
        child: const Icon(
          Icons.receipt_long_outlined,
          color: ShifaColors.primaryDark,
          size: 19,
        ),
      ),
      const SizedBox(width: ShifaSpacing.sm),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr(order.pharmacyAr, order.pharmacyEn),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: ShifaColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '${order.reference} · ${context.tr(order.statusAr, order.statusEn)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: ShifaColors.textSecondary),
            ),
          ],
        ),
      ),
      const SizedBox(width: ShifaSpacing.xs),
      Text(
        '₪${order.total.toStringAsFixed(2)}',
        style: const TextStyle(
          color: ShifaColors.textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    ],
  );
}

class _PharmacyOverview extends StatelessWidget {
  const _PharmacyOverview({required this.pharmacies});

  final List<AdminPharmacy> pharmacies;

  @override
  Widget build(BuildContext context) {
    if (pharmacies.isEmpty) {
      return EmptyState(
        icon: Icons.local_pharmacy_outlined,
        title: context.tr('لا توجد صيدليات مسجلة بعد.', 'No pharmacies yet.'),
        message: context.tr(
          'ستظهر الصيدليات هنا بعد تسجيلها على المنصة.',
          'Pharmacies will appear here when they are registered on the platform.',
        ),
        inCard: true,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 520
            ? 1
            : constraints.maxWidth < 880
            ? 2
            : 3;
        return GridView.builder(
          itemCount: pharmacies.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: ShifaSpacing.sm,
            crossAxisSpacing: ShifaSpacing.sm,
            mainAxisExtent: 116,
          ),
          itemBuilder: (context, index) =>
              _PharmacyCard(pharmacy: pharmacies[index]),
        );
      },
    );
  }
}

class _PharmacyCard extends StatelessWidget {
  const _PharmacyCard({required this.pharmacy});

  final AdminPharmacy pharmacy;

  @override
  Widget build(BuildContext context) => SectionCard(
    margin: EdgeInsets.zero,
    padding: const EdgeInsetsDirectional.fromSTEB(
      ShifaSpacing.md,
      12,
      ShifaSpacing.md,
      12,
    ),
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: ShifaColors.primaryContainer,
            borderRadius: BorderRadius.circular(ShifaRadii.control),
          ),
          child: const Icon(
            Icons.local_pharmacy_outlined,
            color: ShifaColors.primaryDark,
          ),
        ),
        const SizedBox(width: ShifaSpacing.sm),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                pharmacy.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ShifaColors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                pharmacy.area,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: ShifaColors.textSecondary),
              ),
              Text(
                pharmacy.adminName == null
                    ? context.tr('لا يوجد مدير معيّن', 'No manager assigned')
                    : context.tr(
                        'المدير: ${pharmacy.adminName}',
                        'Manager: ${pharmacy.adminName}',
                      ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: pharmacy.adminName == null
                      ? ShifaColors.warning
                      : ShifaColors.success,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: ShifaSpacing.xs),
        Icon(
          pharmacy.adminUserId == null
              ? Icons.person_off_outlined
              : Icons.verified_user_outlined,
          size: 18,
          color: pharmacy.adminUserId == null
              ? ShifaColors.warning
              : ShifaColors.success,
        ),
      ],
    ),
  );
}
