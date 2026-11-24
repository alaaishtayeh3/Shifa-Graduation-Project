import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../app/app_routes.dart';
import '../l10n/app_locale.dart';
import '../models/admin_models.dart';
import '../models/donation_record.dart';
import '../models/json_helpers.dart';
import '../models/order.dart';
import '../services/admin_api.dart';
import '../services/patient_api.dart';
import '../theme_tokens.dart';
import 'common_widgets.dart';

/// One tab of a dashboard.
class AdminTab {
  const AdminTab({required this.label, required this.icon, required this.body});

  final String label;
  final IconData icon;
  final Widget body;
}

/// Responsive frame for pharmacy and platform administration dashboards.
/// Only users with one of [roles] see the tab content.
class AdminScaffold extends StatelessWidget {
  const AdminScaffold({
    super.key,
    required this.title,
    required this.roles,
    required this.tabs,
  });

  final String title;
  final Set<String> roles;
  final List<AdminTab> tabs;

  Widget _dashboardContent(BuildContext context) => AuthGate(
    roles: roles,
    builder: (context) => TabBarView(
      children: [
        for (final tab in tabs)
          Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(ShifaSpacing.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1050),
                child: tab.body,
              ),
            ),
          ),
      ],
    ),
  );

  void _selectTab(TabController controller, int index) {
    if (index >= 0 && index < tabs.length && index != controller.index) {
      controller.animateTo(index);
    }
  }

  void _showMoreTabs(
    BuildContext context,
    TabController controller,
    int primaryCount,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                ShifaSpacing.xl,
                ShifaSpacing.xs,
                ShifaSpacing.xl,
                ShifaSpacing.xs,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  context.tr('المزيد', 'More'),
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: ShifaColors.textPrimary),
                ),
              ),
            ),
            for (var index = primaryCount; index < tabs.length; index++)
              ListTile(
                leading: Icon(tabs[index].icon),
                title: Text(tabs[index].label),
                selected: controller.index == index,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _selectTab(controller, index);
                },
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _appBarActions(BuildContext context) => [
    const LanguageToggle(compact: true),
    IconButton(
      tooltip: context.tr('حسابي', 'My account'),
      onPressed: () =>
          Navigator.of(context).pushNamed(AppRoutes.patientAccount),
      icon: const Icon(Icons.person_outline_rounded),
    ),
  ];

  Widget _desktopSidebar(BuildContext context, TabController controller) =>
      SizedBox(
        width: 248,
        child: ColoredBox(
          color: ShifaColors.surface,
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    ShifaSpacing.xl,
                    ShifaSpacing.xl,
                    ShifaSpacing.md,
                    ShifaSpacing.xl,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: ShifaColors.primary,
                          borderRadius: BorderRadius.circular(
                            ShifaRadii.control,
                          ),
                        ),
                        child: const Icon(
                          Icons.health_and_safety_rounded,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: ShifaSpacing.xs),
                      Expanded(
                        child: Text(
                          'SHIFA',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: ShifaColors.primaryDark,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: ShifaColors.border),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: ShifaSpacing.xs,
                      vertical: ShifaSpacing.md,
                    ),
                    children: [
                      for (var index = 0; index < tabs.length; index++)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: ShifaSpacing.xxs,
                          ),
                          child: ListTile(
                            leading: Icon(tabs[index].icon),
                            title: Text(tabs[index].label),
                            selected: controller.index == index,
                            selectedColor: ShifaColors.primaryDark,
                            selectedTileColor: ShifaColors.primaryContainer,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                ShifaRadii.control,
                              ),
                            ),
                            onTap: () => _selectTab(controller, index),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _tabletRail(BuildContext context, TabController controller) =>
      ColoredBox(
        color: ShifaColors.surface,
        child: SafeArea(
          child: NavigationRail(
            extended: true,
            minExtendedWidth: 216,
            scrollable: true,
            selectedIndex: controller.index,
            selectedIconTheme: const IconThemeData(
              color: ShifaColors.primaryDark,
            ),
            unselectedIconTheme: const IconThemeData(
              color: ShifaColors.textSecondary,
            ),
            onDestinationSelected: (index) => _selectTab(controller, index),
            leading: Padding(
              padding: const EdgeInsetsDirectional.only(
                top: ShifaSpacing.md,
                bottom: ShifaSpacing.md,
              ),
              child: Text(
                'SHIFA',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: ShifaColors.primaryDark,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            destinations: [
              for (final tab in tabs)
                NavigationRailDestination(
                  icon: Icon(tab.icon),
                  label: Text(tab.label),
                ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: tabs.length,
    child: Builder(
      builder: (context) {
        final controller = DefaultTabController.of(context);
        return AnimatedBuilder(
          animation: controller,
          builder: (context, _) => LayoutBuilder(
            builder: (context, constraints) {
              final mobile = constraints.maxWidth < ShifaBreakpoints.navigation;
              final tablet = constraints.maxWidth < ShifaBreakpoints.wide;
              if (mobile) {
                final primaryCount = tabs.length < 3 ? tabs.length : 3;
                final hasMore = tabs.length > primaryCount;
                final selectedIndex = controller.index < primaryCount
                    ? controller.index
                    : primaryCount;
                return Scaffold(
                  appBar: AppBar(
                    title: Text(title),
                    backgroundColor: ShifaColors.surface,
                    surfaceTintColor: ShifaColors.surface,
                    actions: _appBarActions(context),
                  ),
                  body: _dashboardContent(context),
                  bottomNavigationBar: NavigationBar(
                    selectedIndex: selectedIndex,
                    onDestinationSelected: (index) {
                      if (hasMore && index == primaryCount) {
                        _showMoreTabs(context, controller, primaryCount);
                      } else {
                        _selectTab(controller, index);
                      }
                    },
                    destinations: [
                      for (var index = 0; index < primaryCount; index++)
                        NavigationDestination(
                          icon: Icon(tabs[index].icon),
                          label: tabs[index].label,
                        ),
                      if (hasMore)
                        NavigationDestination(
                          icon: const Icon(Icons.more_horiz_rounded),
                          label: context.tr('المزيد', 'More'),
                        ),
                    ],
                  ),
                );
              }

              return Scaffold(
                backgroundColor: ShifaColors.background,
                body: Row(
                  children: [
                    if (tablet) ...[
                      _tabletRail(context, controller),
                      const VerticalDivider(
                        width: 1,
                        color: ShifaColors.border,
                      ),
                    ] else ...[
                      _desktopSidebar(context, controller),
                      const VerticalDivider(
                        width: 1,
                        color: ShifaColors.border,
                      ),
                    ],
                    Expanded(
                      child: Column(
                        children: [
                          AppBar(
                            title: Text(title),
                            backgroundColor: ShifaColors.surface,
                            surfaceTintColor: ShifaColors.surface,
                            actions: _appBarActions(context),
                          ),
                          Expanded(child: _dashboardContent(context)),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    ),
  );
}

/// A number with a label, for the top of a page.
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.color = shifaDeepGreen,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 150),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE9F0EC)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: shifaMuted),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                style: const TextStyle(color: shifaMuted, fontSize: 12.5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w800,
            fontSize: 22,
          ),
        ),
      ],
    ),
  );
}

class BlockTitle extends StatelessWidget {
  const BlockTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 10),
    child: Text(
      text,
      style: const TextStyle(
        color: shifaInk,
        fontWeight: FontWeight.w800,
        fontSize: 17,
      ),
    ),
  );
}

/// Asks for a line of text (a reason, a name...). Null if cancelled.
Future<String?> askForText(
  BuildContext context, {
  required String title,
  required String label,
  bool required = false,
  String confirmLabel = 'OK',
  String? initial,
}) => showDialog<String>(
  context: context,
  builder: (_) => _TextPromptDialog(
    title: title,
    label: label,
    required: required,
    confirmLabel: confirmLabel,
    initial: initial,
  ),
);

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.label,
    required this.required,
    required this.confirmLabel,
    this.initial,
  });

  final String title;
  final String label;
  final bool required;
  final String confirmLabel;
  final String? initial;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm() {
    final text = _controller.text.trim();
    if (widget.required && text.isEmpty) {
      setState(
        () =>
            _error = context.tr('هذا الحقل مطلوب.', 'This field is required.'),
      );
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      autofocus: true,
      maxLines: 3,
      decoration: InputDecoration(
        labelText: widget.label,
        errorText: _error,
        border: const OutlineInputBorder(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.tr('تراجع', 'Cancel')),
      ),
      FilledButton(onPressed: _confirm, child: Text(widget.confirmLabel)),
    ],
  );
}

// ---------------------------------------------------------------------------------------------
// Reports (pharmacy and platform)
// ---------------------------------------------------------------------------------------------

/// Sales numbers for a date range: key figures, a daily chart and the best sellers.
/// The platform version adds users, pharmacies and donations.
class ReportsView extends StatefulWidget {
  const ReportsView({super.key, required this.platform});

  final bool platform;

  @override
  State<ReportsView> createState() => _ReportsViewState();
}

class _ReportsViewState extends State<ReportsView> {
  int _days = 30;
  bool _exporting = false;

  ReportRange get _range => lastDays(_days);

  Future<void> _exportCsv() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    final range = _range;
    try {
      final bytes = await PharmacyAdminApi.topMedicinesCsv(range);
      final output = await FilePicker.saveFile(
        dialogTitle: context.tr(
          'تصدير أفضل الأدوية مبيعًا',
          'Export best-selling medicines',
        ),
        fileName:
            'shifa-best-selling-medicines-${range.from}-to-${range.to}.csv',
        type: FileType.custom,
        allowedExtensions: const ['csv'],
        bytes: bytes,
      );
      if (!mounted) return;
      if (kIsWeb || output != null) {
        showMessage(
          context,
          context.tr('تم تجهيز ملف CSV.', 'The CSV file is ready.'),
        );
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PageHeading(
        title: widget.platform
            ? context.tr('تقارير المنصة', 'Platform reports')
            : context.tr('تقارير الصيدلية', 'Pharmacy reports'),
        subtitle: widget.platform
            ? context.tr(
                'ملخص النشاط والإيرادات خلال الفترة المحددة.',
                'Platform activity and revenue for the selected period.',
              )
            : context.tr(
                'تابع أداء صيدليتك ومبيعات الأدوية خلال الفترة المحددة.',
                'Review your pharmacy performance and medicine sales for the selected period.',
              ),
        trailing: widget.platform
            ? null
            : OutlinedButton.icon(
                onPressed: _exporting ? null : _exportCsv,
                icon: _exporting
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_outlined),
                label: Text(context.tr('تصدير CSV', 'Export CSV')),
              ),
      ),
      Wrap(
        spacing: ShifaSpacing.xs,
        runSpacing: ShifaSpacing.xs,
        children: [
          for (final days in const [7, 30, 90])
            ChoiceChip(
              label: Text(context.tr('آخر $days يومًا', 'Last $days days')),
              selected: _days == days,
              onSelected: (_) => setState(() => _days = days),
            ),
        ],
      ),
      const SizedBox(height: ShifaSpacing.md),
      AsyncSection<ReportSummary>(
        key: ValueKey('report-summary-$_days-${widget.platform}'),
        load: () => widget.platform
            ? PlatformAdminApi.summary(_range)
            : PharmacyAdminApi.summary(_range),
        builder: (context, summary, _) =>
            _ReportSummaryBody(summary: summary, platform: widget.platform),
      ),
      AsyncSection<List<SalesDay>>(
        key: ValueKey('report-sales-$_days-${widget.platform}'),
        load: () => widget.platform
            ? PlatformAdminApi.salesByDay(_range)
            : PharmacyAdminApi.salesByDay(_range),
        builder: (context, days, _) => SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr('الإيراد اليومي', 'Daily revenue'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: ShifaColors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: ShifaSpacing.sm),
              SalesChart(days: days),
            ],
          ),
        ),
      ),
      AsyncSection<List<TopMedicine>>(
        key: ValueKey('report-medicines-$_days-${widget.platform}'),
        load: () => widget.platform
            ? PlatformAdminApi.topMedicines(_range)
            : PharmacyAdminApi.topMedicines(_range),
        builder: (context, medicines, _) =>
            _TopMedicinesReport(medicines: medicines),
      ),
      if (widget.platform)
        AsyncSection<List<TopPharmacy>>(
          key: ValueKey('report-pharmacies-$_days'),
          load: () => PlatformAdminApi.topPharmacies(_range),
          builder: (context, pharmacies, _) =>
              _TopPharmaciesReport(pharmacies: pharmacies),
        ),
    ],
  );
}

class _ReportSummaryBody extends StatelessWidget {
  const _ReportSummaryBody({required this.summary, required this.platform});

  final ReportSummary summary;
  final bool platform;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('من ${s.from} إلى ${s.to}', 'From ${s.from} to ${s.to}'),
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: ShifaColors.textSecondary),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        Wrap(
          spacing: ShifaSpacing.sm,
          runSpacing: ShifaSpacing.sm,
          children: [
            KpiCard(
              label: context.tr(
                'الإيراد (الطلبات المكتملة)',
                'Revenue (completed orders)',
              ),
              value: shekel(s.revenue),
              icon: Icons.payments_outlined,
            ),
            KpiCard(
              label: context.tr('كل الطلبات', 'All orders'),
              value: '${s.totalOrders}',
              icon: Icons.receipt_long_outlined,
            ),
            KpiCard(
              label: context.tr('المكتملة', 'Completed'),
              value: '${s.completedOrders}',
              icon: Icons.check_circle_outline,
            ),
            KpiCard(
              label: context.tr('متوسط الطلب', 'Average order'),
              value: shekel(s.averageOrderValue),
              icon: Icons.balance_outlined,
            ),
            KpiCard(
              label: context.tr('نسبة الإلغاء والرفض', 'Cancelled or rejected'),
              value: '${(s.cancellationRate * 100).toStringAsFixed(1)}%',
              icon: Icons.cancel_outlined,
              color: ShifaColors.error,
            ),
            KpiCard(
              label: context.tr('التقييم', 'Rating'),
              value: s.ratingAverage == null
                  ? '—'
                  : '${s.ratingAverage!.toStringAsFixed(1)} (${s.ratingCount})',
              icon: Icons.star_outline_rounded,
            ),
          ],
        ),
        const SizedBox(height: ShifaSpacing.md),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('تفصيل الإيراد', 'Revenue breakdown'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: ShifaColors.textPrimary,
                ),
              ),
              const SizedBox(height: ShifaSpacing.sm),
              _Line(context.tr('الأدوية', 'Medicines'), shekel(s.itemsRevenue)),
              _Line(
                context.tr('رسوم التوصيل', 'Delivery fees'),
                shekel(s.deliveryFees),
              ),
              _Line(
                context.tr('استلام من الصيدلية', 'Pickup orders'),
                '${s.pickupOrders} · ${shekel(s.pickupRevenue)}',
              ),
              _Line(
                context.tr('توصيل', 'Delivery orders'),
                '${s.deliveryOrders} · ${shekel(s.deliveryRevenue)}',
              ),
              _Line(
                context.tr('وصفات تمت مراجعتها', 'Prescriptions reviewed'),
                context.tr(
                  '${s.prescriptionsApproved} موافقة · ${s.prescriptionsRejected} رفض',
                  '${s.prescriptionsApproved} approved · ${s.prescriptionsRejected} rejected',
                ),
              ),
            ],
          ),
        ),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('الطلبات حسب الحالة', 'Orders by status'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: ShifaColors.textPrimary,
                ),
              ),
              const SizedBox(height: ShifaSpacing.sm),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in s.byStatus.entries)
                    if (entry.value > 0)
                      StatusChip(
                        label:
                            '${_statusName(context, entry.key)}: ${entry.value}',
                        color: orderStatusColor(entry.key),
                      ),
                  if (s.totalOrders == 0)
                    Text(
                      context.tr(
                        'لا توجد طلبات في هذه الفترة.',
                        'No orders in this period.',
                      ),
                      style: const TextStyle(color: ShifaColors.textSecondary),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (platform && s.platform != null)
          _PlatformBlock(platform: s.platform!),
      ],
    );
  }
}

class _TopMedicinesReport extends StatelessWidget {
  const _TopMedicinesReport({required this.medicines});

  final List<TopMedicine> medicines;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('الأدوية الأكثر مبيعًا', 'Best-selling medicines'),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: ShifaColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        if (medicines.isEmpty)
          EmptyState(
            icon: Icons.medication_outlined,
            title: context.tr(
              'لا توجد مبيعات مكتملة في هذه الفترة.',
              'No completed medicine sales in this period.',
            ),
            inCard: true,
          ),
        for (final medicine in medicines)
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              vertical: ShifaSpacing.xs,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final name = Text('${medicine.name} · ${medicine.strength}');
                final value = Text(
                  context.tr(
                    '${medicine.units} وحدة · ${shekel(medicine.revenue)}',
                    '${medicine.units} units · ${shekel(medicine.revenue)}',
                  ),
                  style: const TextStyle(
                    color: ShifaColors.primaryDark,
                    fontWeight: FontWeight.w700,
                  ),
                );
                if (constraints.maxWidth < 440) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [name, const SizedBox(height: 2), value],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: name),
                    const SizedBox(width: 8),
                    value,
                  ],
                );
              },
            ),
          ),
      ],
    ),
  );
}

class _TopPharmaciesReport extends StatelessWidget {
  const _TopPharmaciesReport({required this.pharmacies});

  final List<TopPharmacy> pharmacies;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('ترتيب الصيدليات', 'Pharmacy ranking'),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: ShifaColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        if (pharmacies.isEmpty)
          EmptyState(
            icon: Icons.local_pharmacy_outlined,
            title: context.tr(
              'لا توجد بيانات صيدليات لهذه الفترة.',
              'No pharmacy data for this period.',
            ),
            inCard: true,
          ),
        for (final pharmacy in pharmacies)
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              vertical: ShifaSpacing.xs,
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: ShifaSpacing.sm,
              runSpacing: ShifaSpacing.xs,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: Text('${pharmacy.name} (${pharmacy.area})'),
                ),
                if (pharmacy.averageRating != null)
                  Text(
                    '★ ${pharmacy.averageRating!.toStringAsFixed(1)}',
                    style: const TextStyle(color: ShifaColors.rating),
                  ),
                Text(
                  context.tr(
                    '${pharmacy.completedOrders} طلب · ${shekel(pharmacy.revenue)}',
                    '${pharmacy.completedOrders} orders · ${shekel(pharmacy.revenue)}',
                  ),
                  style: const TextStyle(
                    color: ShifaColors.primaryDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

String _statusName(BuildContext context, String status) => switch (status) {
  'awaiting_prescription' => context.tr(
    'بانتظار الوصفة',
    'Awaiting prescription',
  ),
  'pending' => context.tr('معلّق', 'Pending'),
  'confirmed' => context.tr('مؤكد', 'Confirmed'),
  'preparing' => context.tr('قيد التجهيز', 'Preparing'),
  'ready' => context.tr('جاهز', 'Ready'),
  'out_for_delivery' => context.tr('في الطريق', 'Out for delivery'),
  'completed' => context.tr('مكتمل', 'Completed'),
  'rejected' => context.tr('مرفوض', 'Rejected'),
  'cancelled' => context.tr('ملغى', 'Cancelled'),
  _ => status,
};

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.symmetric(vertical: ShifaSpacing.xxs),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final labelWidget = Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: ShifaColors.textSecondary),
        );
        final valueWidget = Text(
          value,
          textAlign: TextAlign.end,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: ShifaColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        );
        if (constraints.maxWidth < 380) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [labelWidget, valueWidget],
          );
        }
        return Row(
          children: [
            Expanded(child: labelWidget),
            valueWidget,
          ],
        );
      },
    ),
  );
}

class _PlatformBlock extends StatelessWidget {
  const _PlatformBlock({required this.platform});

  final PlatformSection platform;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('المنصة', 'The platform'),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: ShifaColors.textPrimary,
          ),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        _Line(
          context.tr('المستخدمون (جدد في الفترة)', 'Users (new in the period)'),
          '${platform.usersTotal} (${platform.usersNew})',
        ),
        for (final entry in platform.usersByRole.entries)
          _Line('   ${roleLabel(context, entry.key)}', '${entry.value}'),
        _Line(
          context.tr(
            'الصيدليات (لها مبيعات في الفترة)',
            'Pharmacies (with sales in the period)',
          ),
          '${platform.pharmaciesTotal} (${platform.pharmaciesActive})',
        ),
        _Line(
          context.tr('أدوية في الكتالوج', 'Medicines in the catalog'),
          '${platform.medicinesInCatalog}',
        ),
        _Line(
          context.tr('تبرعات مُرسلة في الفترة', 'Donations sent in the period'),
          '${platform.donationsSubmitted}',
        ),
        for (final entry in platform.donationsByStatus.entries)
          if (entry.value > 0)
            _Line(
              '   ${donationStatusLabel(context, entry.key)}',
              '${entry.value}',
            ),
      ],
    ),
  );
}

/// Bars for the revenue of each day. Hover or long-press a bar to see the day and amount.
class SalesChart extends StatelessWidget {
  const SalesChart({super.key, required this.days});

  final List<SalesDay> days;

  @override
  Widget build(BuildContext context) {
    final peak = days.fold<double>(
      0,
      (max, d) => d.revenue > max ? d.revenue : max,
    );
    if (days.isEmpty || peak == 0) {
      return Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          vertical: ShifaSpacing.lg,
        ),
        child: Text(
          context.tr(
            'لا يوجد إيراد في هذه الفترة.',
            'No revenue in this period.',
          ),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: ShifaColors.textSecondary,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('أعلى يوم: ${shekel(peak)}', 'Best day: ${shekel(peak)}'),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: ShifaColors.textSecondary,
          ),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        SizedBox(
          height: 120,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final day in days)
                Expanded(
                  child: Tooltip(
                    message:
                        '${day.date}\n${shekel(day.revenue)} · ${context.tr('${day.orders} طلب', '${day.orders} orders')}',
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1),
                      child: FractionallySizedBox(
                        heightFactor: day.revenue == 0
                            ? 0.015
                            : (day.revenue / peak).clamp(0.03, 1.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: day.revenue == 0
                                ? ShifaColors.borderSubtle
                                : ShifaColors.primary,
                            borderRadius: BorderRadius.circular(
                              ShifaRadii.small,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: ShifaSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              days.first.date,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: ShifaColors.textSecondary,
              ),
            ),
            Text(
              days.last.date,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: ShifaColors.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Donation review (pharmacy and platform)
// ---------------------------------------------------------------------------------------------

/// The donations waiting for a decision, with the actions allowed for each.
class DonationReviewView extends StatefulWidget {
  const DonationReviewView({super.key});

  @override
  State<DonationReviewView> createState() => _DonationReviewViewState();
}

class _DonationReviewViewState extends State<DonationReviewView> {
  String? _status = 'pending_review';
  int _version = 0;
  final Set<int> _busyIds = {};

  Color _statusColor(String status) => switch (status) {
    'preliminarily_accepted' => ShifaColors.success,
    'under_review' => ShifaColors.info,
    'rejected' => ShifaColors.error,
    _ => ShifaColors.warning,
  };

  void _reload() => setState(() => _version++);

  Future<void> _move(DonationRecord donation, String status) async {
    if (_busyIds.contains(donation.id)) return;
    setState(() => _busyIds.add(donation.id));
    String? note;
    try {
      if (status == 'rejected') {
        note = await askForText(
          context,
          title: context.tr('سبب الرفض', 'Reason for rejecting'),
          label: context.tr(
            'اكتب السبب ليراه المتبرع',
            'Write the reason the donor will see',
          ),
          required: true,
          confirmLabel: context.tr('رفض التبرع', 'Reject donation'),
        );
        if (note == null || !mounted) return;
      }
      await DonationReviewApi.review(donation.id, status, note: note);
      if (!mounted) return;
      showMessage(context, switch (status) {
        'under_review' => context.tr(
          'بدأت مراجعة التبرع.',
          'Donation review started.',
        ),
        'preliminarily_accepted' => context.tr(
          'تم قبول التبرع مبدئيًا.',
          'Donation preliminarily accepted.',
        ),
        'rejected' => context.tr('تم رفض التبرع.', 'Donation rejected.'),
        _ => context.tr('تم تحديث التبرع.', 'Donation updated.'),
      });
      _reload();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busyIds.remove(donation.id));
    }
  }

  Future<void> _photo(DonationRecord donation) => showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: FutureBuilder(
                  future: DonationsApi.photo(donation.id),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done)
                      return const CircularProgressIndicator();
                    if (snapshot.hasError)
                      return Text(errorText(context, snapshot.error!));
                    return InteractiveViewer(
                      child: Image.memory(snapshot.data!),
                    );
                  },
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(dialogContext.tr('إغلاق', 'Close')),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PageHeading(
        title: context.tr('مراجعة التبرعات', 'Donation review'),
        subtitle: context.tr(
          'راجع التبرعات المشتركة واتخذ الإجراء المناسب لكل حالة.',
          'Review the shared donation queue and take the next allowed action.',
        ),
      ),
      Wrap(
        spacing: ShifaSpacing.xs,
        runSpacing: ShifaSpacing.xs,
        children: [
          for (final status in const [
            null,
            'pending_review',
            'under_review',
            'preliminarily_accepted',
            'rejected',
          ])
            ChoiceChip(
              label: Text(
                status == null
                    ? context.tr('الكل', 'All')
                    : donationStatusLabel(context, status),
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
      AsyncSection<List<DonationRecord>>(
        key: ValueKey('donations$_version'),
        load: () => DonationReviewApi.queue(status: _status),
        builder: (context, donations, _) {
          if (donations.isEmpty) {
            final filtered = _status != null;
            return EmptyState(
              icon: Icons.volunteer_activism_outlined,
              title: context.tr(
                'لا توجد تبرعات في هذه القائمة.',
                'No donations in this list.',
              ),
              message: filtered
                  ? context.tr(
                      'جرّب حالة أخرى أو اعرض جميع التبرعات.',
                      'Try another status or view all donations.',
                    )
                  : null,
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
              for (final d in donations)
                SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: ShifaSpacing.sm,
                        runSpacing: ShifaSpacing.xs,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: Text(
                              d.medicineName,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: ShifaColors.textPrimary,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ),
                          StatusChip(
                            label: donationStatusLabel(context, d.status),
                            color: _statusColor(d.status),
                          ),
                        ],
                      ),
                      const SizedBox(height: ShifaSpacing.xs),
                      Text(
                        '${d.strength} · ${d.form} · ${context.tr('الكمية', 'Quantity')}: ${d.quantity}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: ShifaColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        context.tr(
                          'انتهاء الصلاحية: ${d.expiryDate} · المنطقة: ${d.approximateArea} · المتبرع: ${d.donorName ?? ''}',
                          'Expires: ${d.expiryDate} · Area: ${d.approximateArea} · Donor: ${d.donorName ?? ''}',
                        ),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: ShifaColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                      if (d.storageConditions != null)
                        Text(
                          context.tr(
                            'التخزين: ${d.storageConditions}',
                            'Storage: ${d.storageConditions}',
                          ),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: ShifaColors.textSecondary),
                        ),
                      if (d.notes != null)
                        Text(
                          context.tr(
                            'ملاحظات: ${d.notes}',
                            'Notes: ${d.notes}',
                          ),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: ShifaColors.textSecondary),
                        ),
                      if (d.reviewNote != null)
                        Text(
                          context.tr(
                            'ملاحظة المراجعة: ${d.reviewNote}',
                            'Review note: ${d.reviewNote}',
                          ),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: _statusColor(d.status),
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      if (_busyIds.contains(d.id)) ...[
                        const SizedBox(height: ShifaSpacing.xs),
                        Row(
                          children: [
                            const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(width: ShifaSpacing.xs),
                            Text(
                              context.tr(
                                'جارٍ حفظ المراجعة…',
                                'Saving review…',
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: ShifaSpacing.sm),
                      Wrap(
                        spacing: ShifaSpacing.sm,
                        runSpacing: ShifaSpacing.xs,
                        children: [
                          if (d.hasPhoto)
                            OutlinedButton.icon(
                              onPressed: () => _photo(d),
                              icon: const Icon(Icons.photo_outlined, size: 18),
                              label: Text(
                                context.tr('صورة العبوة', 'Package photo'),
                              ),
                            ),
                          if (d.status == 'pending_review')
                            FilledButton.tonalIcon(
                              onPressed: _busyIds.contains(d.id)
                                  ? null
                                  : () => _move(d, 'under_review'),
                              icon: const Icon(
                                Icons.manage_search_rounded,
                                size: 18,
                              ),
                              label: Text(
                                context.tr('بدء المراجعة', 'Start review'),
                              ),
                            ),
                          if (d.status == 'under_review')
                            FilledButton.icon(
                              onPressed: _busyIds.contains(d.id)
                                  ? null
                                  : () => _move(d, 'preliminarily_accepted'),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: Text(
                                context.tr(
                                  'قبول مبدئي',
                                  'Accept preliminarily',
                                ),
                              ),
                            ),
                          if (d.status == 'pending_review' ||
                              d.status == 'under_review')
                            OutlinedButton.icon(
                              onPressed: _busyIds.contains(d.id)
                                  ? null
                                  : () => _move(d, 'rejected'),
                              icon: const Icon(Icons.close_rounded, size: 18),
                              label: Text(context.tr('رفض', 'Reject')),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: ShifaColors.error,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );
}
