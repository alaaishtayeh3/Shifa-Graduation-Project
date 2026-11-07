import 'package:flutter/material.dart';

import '../app/app_routes.dart';
import '../l10n/app_locale.dart';
import '../models/admin_models.dart';
import '../models/donation_record.dart';
import '../models/json_helpers.dart';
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

/// The frame of a dashboard: title, language switch, a way back to the account page and tabs.
/// Only users with one of [roles] see the tabs; everybody else is asked to sign in.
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

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: tabs.length,
    child: Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        actions: [
          const LanguageToggle(compact: true),
          IconButton(
            tooltip: context.tr('حسابي', 'My account'),
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.patientAccount),
            icon: const Icon(Icons.person_outline_rounded),
          ),
        ],
        bottom: TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            for (final tab in tabs)
              Tab(icon: Icon(tab.icon, size: 20), text: tab.label),
          ],
        ),
      ),
      body: AuthGate(
        roles: roles,
        builder: (context) => TabBarView(
          children: [
            for (final tab in tabs)
              Align(
                alignment: Alignment.topCenter,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1050),
                    child: tab.body,
                  ),
                ),
              ),
          ],
        ),
      ),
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

class _ReportData {
  const _ReportData(this.summary, this.sales, this.medicines, this.pharmacies);

  final ReportSummary summary;
  final List<SalesDay> sales;
  final List<TopMedicine> medicines;
  final List<TopPharmacy> pharmacies;
}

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

  Future<_ReportData> _load() async {
    final range = lastDays(_days);
    if (widget.platform) {
      final results = await Future.wait<Object>([
        PlatformAdminApi.summary(range),
        PlatformAdminApi.salesByDay(range),
        PlatformAdminApi.topMedicines(range),
        PlatformAdminApi.topPharmacies(range),
      ]);
      return _ReportData(
        results[0] as ReportSummary,
        results[1] as List<SalesDay>,
        results[2] as List<TopMedicine>,
        results[3] as List<TopPharmacy>,
      );
    }
    final results = await Future.wait<Object>([
      PharmacyAdminApi.summary(range),
      PharmacyAdminApi.salesByDay(range),
      PharmacyAdminApi.topMedicines(range),
    ]);
    return _ReportData(
      results[0] as ReportSummary,
      results[1] as List<SalesDay>,
      results[2] as List<TopMedicine>,
      const [],
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 8,
        children: [
          for (final days in const [7, 30, 90])
            ChoiceChip(
              label: Text(context.tr('آخر $days يومًا', 'Last $days days')),
              selected: _days == days,
              onSelected: (_) => setState(() => _days = days),
            ),
        ],
      ),
      const SizedBox(height: 14),
      AsyncSection<_ReportData>(
        key: ValueKey('report$_days${widget.platform}'),
        load: _load,
        builder: (context, data, _) =>
            _ReportBody(data: data, platform: widget.platform),
      ),
    ],
  );
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({required this.data, required this.platform});

  final _ReportData data;
  final bool platform;

  @override
  Widget build(BuildContext context) {
    final s = data.summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('من ${s.from} إلى ${s.to}', 'From ${s.from} to ${s.to}'),
          style: const TextStyle(color: shifaMuted, fontSize: 12.5),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 12,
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
              color: const Color(0xFFB3463A),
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
        const SizedBox(height: 14),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('تفصيل الإيراد', 'Revenue breakdown'),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: shifaInk,
                ),
              ),
              const SizedBox(height: 8),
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
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: shifaInk,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in s.byStatus.entries)
                    if (entry.value > 0)
                      Chip(
                        label: Text(
                          '${_statusName(context, entry.key)}: ${entry.value}',
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                  if (s.totalOrders == 0)
                    Text(
                      context.tr(
                        'لا توجد طلبات في هذه الفترة.',
                        'No orders in this period.',
                      ),
                      style: const TextStyle(color: shifaMuted),
                    ),
                ],
              ),
            ],
          ),
        ),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('الإيراد اليومي', 'Daily revenue'),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: shifaInk,
                ),
              ),
              const SizedBox(height: 12),
              SalesChart(days: data.sales),
            ],
          ),
        ),
        if (platform && s.platform != null)
          _PlatformBlock(platform: s.platform!),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr('الأدوية الأكثر مبيعًا', 'Best-selling medicines'),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: shifaInk,
                ),
              ),
              const SizedBox(height: 8),
              if (data.medicines.isEmpty)
                EmptyState(
                  icon: Icons.medication_outlined,
                  title: context.tr(
                    'لا توجد مبيعات مكتملة في هذه الفترة.',
                    'No completed medicine sales in this period.',
                  ),
                  inCard: true,
                ),
              for (final m in data.medicines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(child: Text('${m.name} · ${m.strength}')),
                      Text(
                        context.tr(
                          '${m.units} وحدة · ${shekel(m.revenue)}',
                          '${m.units} units · ${shekel(m.revenue)}',
                        ),
                        style: const TextStyle(
                          color: shifaDeepGreen,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (platform)
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.tr('ترتيب الصيدليات', 'Pharmacy ranking'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: shifaInk,
                  ),
                ),
                const SizedBox(height: 8),
                if (data.pharmacies.isEmpty)
                  EmptyState(
                    icon: Icons.local_pharmacy_outlined,
                    title: context.tr(
                      'لا توجد بيانات صيدليات لهذه الفترة.',
                      'No pharmacy data for this period.',
                    ),
                    inCard: true,
                  ),
                for (final p in data.pharmacies)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(child: Text('${p.name} (${p.area})')),
                        if (p.averageRating != null)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 10),
                            child: Text(
                              '★ ${p.averageRating!.toStringAsFixed(1)}',
                              style: const TextStyle(color: Color(0xFFB98614)),
                            ),
                          ),
                        Text(
                          context.tr(
                            '${p.completedOrders} طلب · ${shekel(p.revenue)}',
                            '${p.completedOrders} orders · ${shekel(p.revenue)}',
                          ),
                          style: const TextStyle(
                            color: shifaDeepGreen,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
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
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: const TextStyle(color: shifaMuted)),
        ),
        Text(
          value,
          style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w700),
        ),
      ],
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
          style: const TextStyle(fontWeight: FontWeight.w800, color: shifaInk),
        ),
        const SizedBox(height: 8),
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
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Text(
          context.tr(
            'لا يوجد إيراد في هذه الفترة.',
            'No revenue in this period.',
          ),
          style: const TextStyle(color: shifaMuted),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('أعلى يوم: ${shekel(peak)}', 'Best day: ${shekel(peak)}'),
          style: const TextStyle(color: shifaMuted, fontSize: 12),
        ),
        const SizedBox(height: 8),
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
                                ? const Color(0xFFE2ECE7)
                                : shifaGreen,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              days.first.date,
              style: const TextStyle(color: shifaMuted, fontSize: 11),
            ),
            Text(
              days.last.date,
              style: const TextStyle(color: shifaMuted, fontSize: 11),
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

  void _reload() => setState(() => _version++);

  Future<void> _move(DonationRecord donation, String status) async {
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
    try {
      await DonationReviewApi.review(donation.id, status, note: note);
      if (mounted) _reload();
    } catch (error) {
      if (mounted) showError(context, error);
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
      Wrap(
        spacing: 8,
        runSpacing: 8,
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
      const SizedBox(height: 14),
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
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              d.medicineName,
                              style: const TextStyle(
                                color: shifaInk,
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          StatusChip(
                            label: donationStatusLabel(context, d.status),
                            color: donationStatusColor(d.status),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${d.strength} · ${d.form} · ${context.tr('الكمية', 'Quantity')}: ${d.quantity}',
                        style: const TextStyle(color: shifaMuted, height: 1.5),
                      ),
                      Text(
                        context.tr(
                          'انتهاء الصلاحية: ${d.expiryDate} · المنطقة: ${d.approximateArea} · المتبرع: ${d.donorName ?? ''}',
                          'Expires: ${d.expiryDate} · Area: ${d.approximateArea} · Donor: ${d.donorName ?? ''}',
                        ),
                        style: const TextStyle(
                          color: shifaMuted,
                          fontSize: 12.5,
                          height: 1.5,
                        ),
                      ),
                      if (d.storageConditions != null)
                        Text(
                          context.tr(
                            'التخزين: ${d.storageConditions}',
                            'Storage: ${d.storageConditions}',
                          ),
                          style: const TextStyle(
                            color: shifaMuted,
                            fontSize: 12.5,
                          ),
                        ),
                      if (d.notes != null)
                        Text(
                          context.tr(
                            'ملاحظات: ${d.notes}',
                            'Notes: ${d.notes}',
                          ),
                          style: const TextStyle(
                            color: shifaMuted,
                            fontSize: 12.5,
                          ),
                        ),
                      if (d.reviewNote != null)
                        Text(
                          context.tr(
                            'ملاحظة المراجعة: ${d.reviewNote}',
                            'Review note: ${d.reviewNote}',
                          ),
                          style: TextStyle(
                            color: donationStatusColor(d.status),
                            fontSize: 12.5,
                          ),
                        ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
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
                              onPressed: () => _move(d, 'under_review'),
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
                              onPressed: () =>
                                  _move(d, 'preliminarily_accepted'),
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
                              onPressed: () => _move(d, 'rejected'),
                              icon: const Icon(Icons.close_rounded, size: 18),
                              label: Text(context.tr('رفض', 'Reject')),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFB3463A),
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
