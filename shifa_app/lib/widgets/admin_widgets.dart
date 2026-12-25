import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../l10n/app_locale.dart';
import '../models/admin_models.dart';
import '../models/donation_record.dart';
import '../models/json_helpers.dart';
import '../services/admin_api.dart';
import '../services/patient_api.dart';
import '../theme_tokens.dart';
import 'admin/admin_charts.dart';
import 'admin/admin_ui.dart';
import 'common_widgets.dart';

export 'admin/admin_shell.dart';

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
  ReportRange? _custom;
  bool _exporting = false;

  ReportRange get _range => _custom ?? lastDays(_days);

  String get _rangeKey => '${_range.from}-${_range.to}';

  Future<void> _pickRange() async {
    final today = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: today.subtract(const Duration(days: 365)),
      lastDate: today,
    );
    if (picked == null || !mounted) return;
    setState(
      () => _custom = (from: apiDate(picked.start), to: apiDate(picked.end)),
    );
  }

  /// One of the platform's report files, as the server writes it.
  Future<void> _exportPlatform(String report) {
    final range = _range;
    return saveCsv(
      context,
      'shifa-$report-${range.from}-to-${range.to}.csv',
      () => PlatformAdminApi.reportCsv(report, range),
    );
  }

  Future<void> _exportCsv() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    final range = _range;
    try {
      final bytes = await PharmacyAdminApi.topMedicinesCsv(range);
      if (!mounted) return;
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
      AdminPageHeader(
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
        actions: [
          if (widget.platform)
            PopupMenuButton<String>(
              tooltip: context.tr('تصدير CSV', 'Export CSV'),
              onSelected: _exportPlatform,
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'sales-by-day',
                  child: Text(context.tr('المبيعات اليومية', 'Daily sales')),
                ),
                PopupMenuItem(
                  value: 'top-medicines',
                  child: Text(context.tr('أفضل الأدوية', 'Top medicines')),
                ),
                PopupMenuItem(
                  value: 'top-pharmacies',
                  child: Text(context.tr('أفضل الصيدليات', 'Top pharmacies')),
                ),
              ],
              child: IgnorePointer(
                child: OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.download_outlined),
                  label: Text(context.tr('تصدير CSV', 'Export CSV')),
                ),
              ),
            )
          else
            OutlinedButton.icon(
              onPressed: _exporting ? null : _exportCsv,
              icon: _exporting
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_outlined),
              label: Text(context.tr('تصدير CSV', 'Export CSV')),
            ),
        ],
      ),
      Wrap(
        spacing: ShifaSpacing.xs,
        runSpacing: ShifaSpacing.xs,
        children: [
          for (final days in const [7, 30, 90])
            ChoiceChip(
              label: Text(context.tr('آخر $days يومًا', 'Last $days days')),
              selected: _custom == null && _days == days,
              onSelected: (_) => setState(() {
                _days = days;
                _custom = null;
              }),
            ),
          ChoiceChip(
            avatar: const Icon(Icons.date_range_outlined, size: 17),
            label: Text(
              _custom == null
                  ? context.tr('فترة مخصصة', 'Custom period')
                  : '${_custom!.from} → ${_custom!.to}',
            ),
            selected: _custom != null,
            onSelected: (_) => _pickRange(),
          ),
        ],
      ),
      const SizedBox(height: ShifaSpacing.md),
      AsyncSection<ReportSummary>(
        key: ValueKey('report-summary-$_rangeKey-${widget.platform}'),
        load: () => widget.platform
            ? PlatformAdminApi.summary(_range)
            : PharmacyAdminApi.summary(_range),
        builder: (context, summary, _) =>
            _ReportSummaryBody(summary: summary, platform: widget.platform),
      ),
      AdminColumns(
        flex: const [3, 2],
        children: [
          AsyncSection<List<SalesDay>>(
            key: ValueKey('report-sales-$_rangeKey-${widget.platform}'),
            load: () => widget.platform
                ? PlatformAdminApi.salesByDay(_range)
                : PharmacyAdminApi.salesByDay(_range),
            builder: (context, days, _) => AdminPanel(
              title: context.tr('الإيراد اليومي', 'Daily revenue'),
              child: SalesChart(days: days),
            ),
          ),
          AsyncSection<List<TopMedicine>>(
            key: ValueKey('report-medicines-$_rangeKey-${widget.platform}'),
            load: () => widget.platform
                ? PlatformAdminApi.topMedicines(_range)
                : PharmacyAdminApi.topMedicines(_range),
            builder: (context, medicines, _) =>
                _TopMedicinesReport(medicines: medicines),
          ),
        ],
      ),
      if (widget.platform)
        AsyncSection<List<TopPharmacy>>(
          key: ValueKey('report-pharmacies-$_rangeKey'),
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
        AdminTileGrid(
          children: [
            StatTile(
              label: context.tr(
                'الإيراد (الطلبات المكتملة)',
                'Revenue (completed orders)',
              ),
              value: shekel(s.revenue),
              icon: Icons.payments_outlined,
            ),
            StatTile(
              label: context.tr('كل الطلبات', 'All orders'),
              value: '${s.totalOrders}',
              icon: Icons.receipt_long_outlined,
              color: ShifaColors.info,
            ),
            StatTile(
              label: context.tr('المكتملة', 'Completed'),
              value: '${s.completedOrders}',
              icon: Icons.check_circle_outline,
            ),
            StatTile(
              label: context.tr('متوسط الطلب', 'Average order'),
              value: shekel(s.averageOrderValue),
              icon: Icons.balance_outlined,
              color: ShifaColors.info,
            ),
            StatTile(
              label: context.tr('نسبة الإلغاء والرفض', 'Cancelled or rejected'),
              value: '${(s.cancellationRate * 100).toStringAsFixed(1)}%',
              icon: Icons.cancel_outlined,
              color: ShifaColors.error,
            ),
            StatTile(
              label: context.tr('التقييم', 'Rating'),
              value: s.ratingAverage == null
                  ? '—'
                  : '${s.ratingAverage!.toStringAsFixed(1)} (${s.ratingCount})',
              icon: Icons.star_outline_rounded,
              color: ShifaColors.rating,
            ),
          ],
        ),
        AdminColumns(
          children: [
            AdminPanel(
              title: context.tr('تفصيل الإيراد', 'Revenue breakdown'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Line(
                    context.tr('الأدوية', 'Medicines'),
                    shekel(s.itemsRevenue),
                  ),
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
            AdminPanel(
              title: context.tr('الطلبات حسب الحالة', 'Orders by status'),
              child: RankBars(
                emptyText: context.tr(
                  'لا توجد طلبات في هذه الفترة.',
                  'No orders in this period.',
                ),
                items: [
                  for (final entry in s.byStatus.entries)
                    if (entry.value > 0)
                      (
                        label: _statusName(context, entry.key),
                        value: entry.value.toDouble(),
                        display: '${entry.value}',
                      ),
                ],
              ),
            ),
          ],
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
  Widget build(BuildContext context) => AdminPanel(
    title: context.tr('الأدوية الأكثر مبيعًا', 'Best-selling medicines'),
    child: RankBars(
      emptyText: context.tr(
        'لا توجد مبيعات مكتملة في هذه الفترة.',
        'No completed medicine sales in this period.',
      ),
      items: [
        for (final medicine in medicines)
          (
            label: '${isolated(medicine.name)} · ${medicine.strength}',
            value: medicine.revenue,
            display: context.tr(
              '${medicine.units} وحدة · ${shekel(medicine.revenue)}',
              '${medicine.units} units · ${shekel(medicine.revenue)}',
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
  Widget build(BuildContext context) => AdminPanel(
    title: context.tr('ترتيب الصيدليات', 'Pharmacy ranking'),
    child: RankBars(
      emptyText: context.tr(
        'لا توجد بيانات صيدليات لهذه الفترة.',
        'No pharmacy data for this period.',
      ),
      items: [
        for (final pharmacy in pharmacies)
          (
            label: '${pharmacy.name} (${pharmacy.area})',
            value: pharmacy.revenue,
            display: [
              if (pharmacy.averageRating != null)
                '★ ${pharmacy.averageRating!.toStringAsFixed(1)}',
              context.tr(
                '${pharmacy.completedOrders} طلب',
                '${pharmacy.completedOrders} orders',
              ),
              shekel(pharmacy.revenue),
            ].join(' · '),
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
  Widget build(BuildContext context) {
    // At most three roles exist; each keeps its colour even when it is empty.
    const roles = ['patient', 'pharmacy_admin', 'platform_admin'];
    return AdminPanel(
      title: context.tr('المنصة', 'The platform'),
      child: AdminColumns(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Line(
                context.tr(
                  'المستخدمون (جدد في الفترة)',
                  'Users (new in the period)',
                ),
                '${platform.usersTotal} (${platform.usersNew})',
              ),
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
                context.tr(
                  'تبرعات مُرسلة في الفترة',
                  'Donations sent in the period',
                ),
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
          SegmentBar(
            emptyText: context.tr('لا يوجد مستخدمون.', 'No users.'),
            parts: [
              for (final role in roles)
                (
                  label: roleLabel(context, role),
                  value: platform.usersByRole[role] ?? 0,
                ),
            ],
          ),
        ],
      ),
    );
  }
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
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: ShifaColors.textSecondary),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('أعلى يوم: ${shekel(peak)}', 'Best day: ${shekel(peak)}'),
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: ShifaColors.textSecondary),
        ),
        TimeColumnChart(
          emptyText: '',
          points: [
            for (final day in days)
              (
                label: day.date.length == 10 ? day.date.substring(5) : day.date,
                value: day.revenue,
                detail:
                    '${shekel(day.revenue)} · ${context.tr('${day.orders} طلب', '${day.orders} orders')}',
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
  const DonationReviewView({super.key, this.showHeading = true});

  /// False when the page around it already has a title.
  final bool showHeading;

  @override
  State<DonationReviewView> createState() => _DonationReviewViewState();
}

class _DonationReviewViewState extends State<DonationReviewView> {
  String? _status = 'pending_review';
  int _version = 0;
  final Set<int> _busyIds = {};
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Color _statusColor(String status) => switch (status) {
    'preliminarily_accepted' => ShifaColors.success,
    'under_review' => ShifaColors.info,
    'rejected' => ShifaColors.error,
    _ => ShifaColors.warning,
  };

  void _reload() => setState(() => _version++);

  Future<void> _move(DonationRecord donation, String status) async {
    if (_busyIds.contains(donation.id)) return;
    String? note;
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
    setState(() => _busyIds.add(donation.id));
    try {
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
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const CircularProgressIndicator();
                    }
                    if (snapshot.hasError) {
                      return Text(errorText(context, snapshot.error!));
                    }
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

  Widget _card(BuildContext context, DonationRecord d) {
    final busy = _busyIds.contains(d.id);
    final expiry = DateTime.tryParse(d.expiryDate);
    final now = DateTime.now();
    final daysLeft = expiry
        ?.difference(DateTime(now.year, now.month, now.day))
        .inDays;
    final open = d.status == 'pending_review' || d.status == 'under_review';
    final waiting = d.createdAt == null
        ? null
        : now.difference(d.createdAt!).inDays;
    return AdminPanel(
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
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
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
          Text(
            '${d.strength} · ${d.form}',
            style: TextStyle(color: ShifaColors.textSecondary),
          ),
          const SizedBox(height: ShifaSpacing.sm),
          Wrap(
            spacing: ShifaSpacing.md,
            runSpacing: ShifaSpacing.xs,
            children: [
              _Fact(
                Icons.inventory_2_outlined,
                context.tr('الكمية', 'Quantity'),
                d.quantity,
              ),
              _Fact(
                Icons.event_outlined,
                context.tr('انتهاء الصلاحية', 'Expires'),
                d.expiryDate,
              ),
              _Fact(
                Icons.place_outlined,
                context.tr('المنطقة', 'Area'),
                d.approximateArea,
              ),
              if (d.donorName != null)
                _Fact(
                  Icons.person_outline,
                  context.tr('المتبرع', 'Donor'),
                  d.donorName!,
                ),
              if (d.storageConditions != null)
                _Fact(
                  Icons.thermostat_outlined,
                  context.tr('التخزين', 'Storage'),
                  d.storageConditions!,
                ),
              if (d.notes != null)
                _Fact(
                  Icons.notes_outlined,
                  context.tr('ملاحظات', 'Notes'),
                  d.notes!,
                ),
            ],
          ),
          if (open && daysLeft != null && daysLeft < 90) ...[
            const SizedBox(height: ShifaSpacing.xs),
            Pill(
              icon: Icons.warning_amber_rounded,
              color: daysLeft < 0 ? ShifaColors.error : ShifaColors.warning,
              label: daysLeft < 0
                  ? context.tr('منتهي الصلاحية', 'Already expired')
                  : context.tr(
                      'تنتهي صلاحيته خلال $daysLeft يومًا',
                      'Expires in $daysLeft days',
                    ),
            ),
          ],
          if (open && waiting != null && waiting > 0) ...[
            const SizedBox(height: ShifaSpacing.xxs),
            Text(
              context.tr(
                'ينتظر منذ $waiting يومًا',
                'Waiting for $waiting days',
              ),
              style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12),
            ),
          ],
          if (d.reviewNote != null) ...[
            const SizedBox(height: ShifaSpacing.xs),
            Text(
              context.tr(
                'ملاحظة المراجعة: ${d.reviewNote}',
                'Review note: ${d.reviewNote}',
              ),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: _statusColor(d.status),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (busy) ...[
            const SizedBox(height: ShifaSpacing.xs),
            Row(
              children: [
                const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: ShifaSpacing.xs),
                Text(context.tr('جارٍ حفظ المراجعة…', 'Saving review…')),
              ],
            ),
          ],
          if (d.hasPhoto || open) ...[
            Divider(height: ShifaSpacing.lg, color: ShifaColors.border),
            Wrap(
              spacing: ShifaSpacing.sm,
              runSpacing: ShifaSpacing.xs,
              children: [
                if (d.status == 'pending_review')
                  FilledButton.tonalIcon(
                    onPressed: busy ? null : () => _move(d, 'under_review'),
                    icon: const Icon(Icons.manage_search_rounded, size: 18),
                    label: Text(context.tr('بدء المراجعة', 'Start review')),
                  ),
                if (d.status == 'under_review')
                  FilledButton.icon(
                    onPressed: busy
                        ? null
                        : () => _move(d, 'preliminarily_accepted'),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(
                      context.tr('قبول مبدئي', 'Accept preliminarily'),
                    ),
                  ),
                if (open)
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => _move(d, 'rejected'),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: Text(context.tr('رفض', 'Reject')),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ShifaColors.error,
                    ),
                  ),
                if (d.hasPhoto)
                  TextButton.icon(
                    onPressed: () => _photo(d),
                    icon: const Icon(Icons.photo_outlined, size: 18),
                    label: Text(context.tr('صورة العبوة', 'Package photo')),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.showHeading)
        AdminPageHeader(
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
          final key = searchKey(_search.text);
          final shown = [
            for (final d in donations)
              if (key.isEmpty ||
                  searchKey(
                    '${d.medicineName} ${d.approximateArea} ${d.donorName ?? ''}',
                  ).contains(key))
                d,
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminSearchField(
                controller: _search,
                hint: context.tr(
                  'ابحث بالدواء أو المنطقة أو المتبرع',
                  'Search by medicine, area or donor',
                ),
                onChanged: () => setState(() {}),
              ),
              const SizedBox(height: ShifaSpacing.sm),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: ShifaSpacing.lg,
                  ),
                  child: Text(
                    context.tr('لا نتائج لهذا البحث.', 'Nothing matches.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: ShifaColors.textSecondary),
                  ),
                ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 900 ? 2 : 1;
                  final width =
                      (constraints.maxWidth - ShifaSpacing.md * (columns - 1)) /
                      columns;
                  return Wrap(
                    spacing: ShifaSpacing.md,
                    children: [
                      for (final d in shown)
                        SizedBox(width: width, child: _card(context, d)),
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
    ],
  );
}

/// A small labelled detail with an icon.
class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: ShifaColors.textSecondary),
      const SizedBox(width: 5),
      Flexible(
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$label: ',
                style: TextStyle(color: ShifaColors.textSecondary),
              ),
              TextSpan(
                text: value,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          style: const TextStyle(fontSize: 12.5),
        ),
      ),
    ],
  );
}
