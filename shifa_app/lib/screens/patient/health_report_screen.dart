import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/health_reading.dart';
import '../../models/health_report.dart';
import '../../models/json_helpers.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';
import 'health_readings_screen.dart'
    show kindLabel, readingKindIcon, readingUnit;

const _arabicMonths = [
  'كانون الثاني',
  'شباط',
  'آذار',
  'نيسان',
  'أيار',
  'حزيران',
  'تموز',
  'آب',
  'أيلول',
  'تشرين الأول',
  'تشرين الثاني',
  'كانون الأول',
];

const _englishMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// How far back the server keeps reports, in months.
const _monthsBack = 24;

String _monthKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}';

DateTime _monthDate(String key) {
  final parts = key.split('-');
  return DateTime(int.parse(parts[0]), int.parse(parts[1]));
}

String monthName(BuildContext context, String key) {
  final date = _monthDate(key);
  final names = context.isArabic ? _arabicMonths : _englishMonths;
  return '${names[date.month - 1]} ${date.year}';
}

String _number(double value) => value == value.roundToDouble()
    ? '${value.round()}'
    : value.toStringAsFixed(1);

String _signed(double value) => value > 0 ? '+${_number(value)}' : _number(value);

String _contextLabel(BuildContext context, GlucoseContext value) =>
    switch (value) {
      GlucoseContext.fasting => context.tr('صائم', 'Fasting'),
      GlucoseContext.afterMeal => context.tr('بعد الأكل', 'After a meal'),
      GlucoseContext.random => context.tr('عشوائي', 'Random'),
    };

Color _highlightColor(String level) => switch (level) {
  'warning' => ShifaColors.error,
  'attention' => ShifaColors.warning,
  'good' => ShifaColors.success,
  _ => ShifaColors.primary,
};

IconData _highlightIcon(String level) => switch (level) {
  'warning' => Icons.warning_amber_rounded,
  'attention' => Icons.error_outline_rounded,
  'good' => Icons.check_circle_outline_rounded,
  _ => Icons.info_outline_rounded,
};

/// The highlight in words.
String highlightText(BuildContext context, ReportHighlight h) {
  final kind = h.kind == null ? '' : kindLabel(context, h.kind!);
  final count = h.count ?? 0;
  return switch (h.code) {
    'bp_very_high' => context.tr(
      'قراءات ضغط مرتفعة جدًا: $count. راجع طبيبك قريبًا.',
      'Very high blood pressure readings: $count. See your doctor soon.',
    ),
    'glucose_low' => context.tr(
      'قراءات سكر منخفضة: $count. ناقشها مع طبيبك.',
      'Low blood sugar readings: $count. Talk them over with your doctor.',
    ),
    'glucose_very_high' => context.tr(
      'قراءات سكر مرتفعة جدًا: $count. ناقشها مع طبيبك.',
      'Very high blood sugar readings: $count. Talk them over with your doctor.',
    ),
    'mostly_out_of_range' => context.tr(
      'أغلب قراءات $kind خارج المعدل الطبيعي ($count من ${h.of ?? count}).',
      'Most ${kind.toLowerCase()} readings were outside the normal range ($count of ${h.of ?? count}).',
    ),
    'low_adherence' => context.tr(
      'التزامك بمواعيد الأدوية ${h.rate}%، أقل من 80%.',
      'You took ${h.rate}% of your doses, under 80%.',
    ),
    'weight_change' => context.tr(
      'تغيّر وزنك هذا الشهر ${ltr('${_signed(h.change ?? 0)} كغ')}.',
      'Your weight changed by ${_signed(h.change ?? 0)} kg this month.',
    ),
    'vaccines_overdue' => context.tr(
      'جرعات تطعيم متأخرة لأطفالك: $count.',
      'Overdue vaccine doses for your children: $count.',
    ),
    'expired_at_home' => context.tr(
      'أدوية منتهية الصلاحية في صندوق أدويتك: $count.',
      'Expired medicines in your medicine box: $count.',
    ),
    'good_adherence' => context.tr(
      'التزام ممتاز بمواعيد الأدوية: ${h.rate}%.',
      'Great job with your doses: ${h.rate}% taken.',
    ),
    'in_range' => context.tr(
      'كل قراءات $kind ضمن المعدل الطبيعي.',
      'All ${kind.toLowerCase()} readings were in the normal range.',
    ),
    'nothing_recorded' => context.tr(
      'لا توجد قراءات أو جرعات مسجّلة في هذا الشهر.',
      'No readings or doses were recorded this month.',
    ),
    _ => h.code,
  };
}

/// A month of the patient's health on one page, to read or show a doctor.
class HealthReportScreen extends StatefulWidget {
  const HealthReportScreen({super.key, this.month});

  /// YYYY-MM to open on; this month when null.
  final String? month;

  @override
  State<HealthReportScreen> createState() => _HealthReportScreenState();
}

class _HealthReportScreenState extends State<HealthReportScreen> {
  late final String _current = _monthKey(DateTime.now());
  late String _month = widget.month ?? _current;
  HealthReport? _report;
  ReportSummary? _summary;
  bool _writing = false;

  bool get _canGoForward => _month.compareTo(_current) < 0;

  bool get _canGoBack {
    final now = _monthDate(_current);
    final oldest = _monthKey(DateTime(now.year, now.month - _monthsBack));
    return _month.compareTo(oldest) > 0;
  }

  void _move(int months) {
    final date = _monthDate(_month);
    setState(() {
      _month = _monthKey(DateTime(date.year, date.month + months));
      _report = null;
      _summary = null;
      _writing = false;
    });
  }

  Future<void> _write() async {
    final month = _month;
    setState(() => _writing = true);
    try {
      final summary = await HealthReportApi.summary(
        month: month,
        language: context.isArabic ? 'ar' : 'en',
      );
      if (mounted && month == _month) setState(() => _summary = summary);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted && month == _month) setState(() => _writing = false);
    }
  }

  Future<void> _copy() async {
    final report = _report;
    if (report == null) return;
    await Clipboard.setData(ClipboardData(text: _plainText(context, report)));
    if (mounted) {
      showMessage(
        context,
        context.tr(
          'نُسخ التقرير. الصقه في رسالة لطبيبك.',
          'Report copied. Paste it into a message to your doctor.',
        ),
      );
    }
  }

  String _plainText(BuildContext context, HealthReport report) {
    final lines = <String>[
      context.tr(
        'تقريري الصحي - ${monthName(context, report.month)}',
        'My health report - ${monthName(context, report.month)}',
      ),
      context.tr(
        'من ${report.from} إلى ${report.to}',
        'From ${report.from} to ${report.to}',
      ),
      '',
    ];
    for (final r in report.readings.values) {
      final average = r.kind == ReadingKind.bloodPressure
          ? '${_number(r.average)}/${_number(r.average2 ?? 0)}'
          : _number(r.average);
      lines.add(
        context.tr(
          '${kindLabel(context, r.kind)}: ${r.count} قراءة، المتوسط $average ${readingUnit(context, r.kind)}، من ${_number(r.min)} إلى ${_number(r.max)}'
              '${r.outOfRange == null ? '' : '، خارج الطبيعي: ${r.outOfRange}'}'
              '${r.change == null ? '' : '، التغيّر ${_signed(r.change!)}'}',
          '${kindLabel(context, r.kind)}: ${r.count} readings, average $average ${readingUnit(context, r.kind)}, from ${_number(r.min)} to ${_number(r.max)}'
              '${r.outOfRange == null ? '' : ', outside normal: ${r.outOfRange}'}'
              '${r.change == null ? '' : ', change ${_signed(r.change!)}'}',
        ),
      );
    }
    if (report.rate != null) {
      lines.add(
        context.tr(
          'الالتزام بالأدوية: ${report.rate}% (${report.taken} من ${report.expected} جرعة)',
          'Medicines taken: ${report.rate}% (${report.taken} of ${report.expected} doses)',
        ),
      );
      for (final m in report.medicines) {
        lines.add('- ${m.name}: ${m.rate}% (${m.taken}/${m.expected})');
      }
    }
    if (report.highlights.isNotEmpty) {
      lines.add('');
      for (final h in report.highlights) {
        lines.add('• ${highlightText(context, h)}');
      }
    }
    if (_summary case final summary?) {
      lines
        ..add('')
        ..add(summary.text);
    }
    lines
      ..add('')
      ..add(
        context.tr(
          'من تطبيق شفاء. ليس تشخيصًا طبيًا.',
          'From the Shifa app. Not a medical diagnosis.',
        ),
      );
    return lines.join('\n');
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('تقريري الشهري', 'My monthly report'),
    selectedIndex: 22,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('تقريري الشهري', 'My monthly report'),
          subtitle: context.tr(
            'قياساتك والتزامك بالأدوية وتطعيمات أطفالك في شهر، مع ملخص ذكي تعرضه على طبيبك.',
            'Your readings, doses and your children\'s vaccines over a month, with a smart summary to show your doctor.',
          ),
          trailing: OutlinedButton.icon(
            onPressed: _report == null ? null : _copy,
            icon: const Icon(Icons.copy_rounded),
            label: Text(context.tr('نسخ التقرير', 'Copy the report')),
          ),
        ),
        AuthGate(
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _MonthSwitcher(
                label: monthName(context, _month),
                running: _month == _current,
                onBack: _canGoBack ? () => _move(-1) : null,
                onForward: _canGoForward ? () => _move(1) : null,
              ),
              const SizedBox(height: ShifaSpacing.md),
              AsyncSection<HealthReport>(
                key: ValueKey('report-$_month'),
                load: () async {
                  final report = await HealthReportApi.get(_month);
                  if (mounted) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && report.month == _month) {
                        setState(() => _report = report);
                      }
                    });
                  }
                  return report;
                },
                builder: (context, report, _) => _body(context, report),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _body(BuildContext context, HealthReport report) {
    if (report.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EmptyState(
            icon: Icons.insert_chart_outlined_rounded,
            title: context.tr(
              'لا توجد بيانات لهذا الشهر بعد.',
              'Nothing recorded for this month yet.',
            ),
            message: context.tr(
              'سجّل قياساتك وجرعات أدويتك، وسيُكتب تقريرك منها تلقائيًا.',
              'Record your readings and doses, and your report writes itself from them.',
            ),
            actionLabel: context.tr('إضافة قياس', 'Add a reading'),
            onAction: () =>
                Navigator.of(context).pushNamed(AppRoutes.patientHealthReadings),
          ),
          const SizedBox(height: ShifaSpacing.md),
          _OtherSection(report: report),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final left = <Widget>[
          if (report.highlights.isNotEmpty) ...[
            _Highlights(report: report),
            const SizedBox(height: ShifaSpacing.md),
          ],
          _SummaryCard(
            summary: _summary,
            writing: _writing,
            onWrite: _write,
          ),
          const SizedBox(height: ShifaSpacing.md),
          _ReadingsSection(report: report),
        ];
        final right = <Widget>[
          _MedicinesSection(report: report),
          const SizedBox(height: ShifaSpacing.md),
          _OtherSection(report: report),
        ];
        final disclaimer = Padding(
          padding: const EdgeInsets.only(top: ShifaSpacing.md),
          child: Text(
            context.tr(
              'هذا التقرير من الأرقام التي سجّلتها أنت، وليس تشخيصًا. اعرضه على طبيبك ليفسّره.',
              'This report comes from the numbers you recorded and is not a diagnosis. Show it to your doctor to read.',
            ),
            style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12.5),
          ),
        );
        if (!wide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...left,
              const SizedBox(height: ShifaSpacing.md),
              ...right,
              disclaimer,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: left,
                  ),
                ),
                const SizedBox(width: ShifaSpacing.md),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: right,
                  ),
                ),
              ],
            ),
            disclaimer,
          ],
        );
      },
    );
  }
}

class _MonthSwitcher extends StatelessWidget {
  const _MonthSwitcher({
    required this.label,
    required this.running,
    required this.onBack,
    required this.onForward,
  });

  final String label;
  final bool running;
  final VoidCallback? onBack;
  final VoidCallback? onForward;

  @override
  Widget build(BuildContext context) => SectionCard(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    child: Row(
      children: [
        IconButton(
          tooltip: context.tr('الشهر السابق', 'Previous month'),
          onPressed: onBack,
          icon: Icon(
            context.isArabic
                ? Icons.chevron_right_rounded
                : Icons.chevron_left_rounded,
          ),
        ),
        Expanded(
          child: Column(
            children: [
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (running)
                Text(
                  context.tr('الشهر جارٍ: حتى اليوم', 'Still running: up to today'),
                  style: TextStyle(
                    color: ShifaColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ),
        IconButton(
          tooltip: context.tr('الشهر التالي', 'Next month'),
          onPressed: onForward,
          icon: Icon(
            context.isArabic
                ? Icons.chevron_left_rounded
                : Icons.chevron_right_rounded,
          ),
        ),
      ],
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: ShifaSpacing.sm),
    child: Row(
      children: [
        Icon(icon, size: 20, color: ShifaColors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );
}

class _Highlights extends StatelessWidget {
  const _Highlights({required this.report});

  final HealthReport report;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          Icons.flag_outlined,
          context.tr('أبرز ما في الشهر', 'This month at a glance'),
        ),
        for (final h in report.highlights)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _highlightColor(h.level).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(ShifaRadii.control),
                border: Border.all(
                  color: _highlightColor(h.level).withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    _highlightIcon(h.level),
                    size: 20,
                    color: _highlightColor(h.level),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      highlightText(context, h),
                      style: const TextStyle(height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.summary,
    required this.writing,
    required this.onWrite,
  });

  final ReportSummary? summary;
  final bool writing;
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) {
    final summary = this.summary;
    return SectionCard(
      color: ShifaColors.primaryContainer.withValues(alpha: 0.35),
      borderColor: ShifaColors.primary.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionTitle(
            Icons.auto_awesome_outlined,
            context.tr('الملخص الذكي', 'Smart summary'),
          ),
          if (summary == null) ...[
            Text(
              context.tr(
                'يقرأ المساعد أرقام هذا الشهر ويكتب لك ملخصًا بسيطًا: ما الجيد، وما يستحق الانتباه، وما تسأل عنه طبيبك.',
                'The assistant reads this month\'s numbers and writes a short summary: what went well, what needs attention, and what to ask your doctor.',
              ),
              style: TextStyle(color: ShifaColors.textSecondary, height: 1.6),
            ),
            const SizedBox(height: ShifaSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                onPressed: writing ? null : onWrite,
                icon: writing
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome_rounded),
                label: Text(
                  writing
                      ? context.tr('يكتب الملخص...', 'Writing...')
                      : context.tr('اكتب الملخص الذكي', 'Write the smart summary'),
                ),
              ),
            ),
          ] else ...[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: StatusChip(
                label: summary.ai
                    ? context.tr('كتبه الذكاء الاصطناعي', 'Written by AI')
                    : context.tr('ملخص من الأرقام', 'Summary from the numbers'),
                color: summary.ai ? ShifaColors.primary : ShifaColors.textSecondary,
              ),
            ),
            const SizedBox(height: ShifaSpacing.sm),
            SelectableText(
              summary.text,
              style: TextStyle(
                color: ShifaColors.textPrimary,
                fontSize: 14.5,
                height: 1.7,
              ),
            ),
            const SizedBox(height: ShifaSpacing.sm),
            Text(
              context.tr(
                'لا يُرسل اسمك ولا بريدك للمساعد، فقط الأرقام وأسماء الأدوية.',
                'Your name and email are not sent to the assistant, only the numbers and medicine names.',
              ),
              style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReadingsSection extends StatelessWidget {
  const _ReadingsSection({required this.report});

  final HealthReport report;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          Icons.monitor_heart_outlined,
          context.tr('القياسات', 'Readings'),
        ),
        if (report.readings.isEmpty)
          Text(
            context.tr(
              'لا توجد قياسات في هذا الشهر.',
              'No readings this month.',
            ),
            style: TextStyle(color: ShifaColors.textSecondary),
          )
        else
          for (final (i, r) in report.readings.values.indexed) ...[
            if (i > 0) const Divider(height: ShifaSpacing.lg),
            _ReadingRow(readings: r),
          ],
        const SizedBox(height: ShifaSpacing.xs),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.patientHealthReadings),
            icon: const Icon(Icons.show_chart_rounded),
            label: Text(
              context.tr('الرسم البياني والتفاصيل', 'Chart and details'),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ReadingRow extends StatelessWidget {
  const _ReadingRow({required this.readings});

  final ReportReadings readings;

  @override
  Widget build(BuildContext context) {
    final r = readings;
    final unit = readingUnit(context, r.kind);
    final pressure = r.kind == ReadingKind.bloodPressure;
    final average = pressure
        ? '${_number(r.average)}/${_number(r.average2 ?? 0)}'
        : _number(r.average);
    final range = pressure
        ? '${_number(r.min)}–${_number(r.max)}'
        : '${_number(r.min)}–${_number(r.max)}';
    final out = r.outOfRange;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: ShifaColors.primaryContainer,
                borderRadius: BorderRadius.circular(ShifaRadii.control),
              ),
              child: Icon(
                readingKindIcon(r.kind),
                size: 20,
                color: ShifaColors.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    kindLabel(context, r.kind),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    context.tr('${r.count} قراءة', '${r.count} readings'),
                    style: TextStyle(
                      color: ShifaColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            if (out != null)
              StatusChip(
                label: out == 0
                    ? context.tr('كلها طبيعية', 'All normal')
                    : context.tr('خارج الطبيعي: $out', 'Outside normal: $out'),
                color: out == 0 ? ShifaColors.success : ShifaColors.warning,
              ),
          ],
        ),
        const SizedBox(height: ShifaSpacing.sm),
        Wrap(
          spacing: ShifaSpacing.lg,
          runSpacing: ShifaSpacing.xs,
          children: [
            _Figure(
              label: context.tr('المتوسط', 'Average'),
              value: average,
              unit: unit,
            ),
            _Figure(
              label: pressure
                  ? context.tr('الانقباضي (الأعلى)', 'Systolic (top)')
                  : context.tr('أقل – أعلى', 'Lowest – highest'),
              value: range,
            ),
            if (r.change case final change?)
              _Figure(
                label: context.tr('التغيّر', 'Change'),
                value: _signed(change),
                unit: unit,
              ),
          ],
        ),
        if (r.byContext.isNotEmpty) ...[
          const SizedBox(height: ShifaSpacing.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final entry in r.byContext.entries)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    '${_contextLabel(context, entry.key)}: ${ltr(_number(entry.value.average))} (${entry.value.count})',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, this.unit});

  final String label;
  final String value;
  final String? unit;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12),
      ),
      Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: ltr(value),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            if (unit != null)
              TextSpan(
                text: ' $unit',
                style: TextStyle(
                  color: ShifaColors.textSecondary,
                  fontSize: 12,
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

Color _rateColor(int rate) => rate >= 90
    ? ShifaColors.success
    : rate >= 80
    ? ShifaColors.warning
    : ShifaColors.error;

class _MedicinesSection extends StatelessWidget {
  const _MedicinesSection({required this.report});

  final HealthReport report;

  @override
  Widget build(BuildContext context) {
    final rate = report.rate;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionTitle(
            Icons.alarm_on_outlined,
            context.tr('الالتزام بالأدوية', 'Taking your medicines'),
          ),
          if (rate == null) ...[
            Text(
              context.tr(
                'لا توجد تذكيرات أدوية في هذا الشهر.',
                'No medicine reminders this month.',
              ),
              style: TextStyle(color: ShifaColors.textSecondary),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.patientReminders),
                icon: const Icon(Icons.add_alarm_rounded),
                label: Text(context.tr('أضف تذكيرًا', 'Add a reminder')),
              ),
            ),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  ltr('$rate%'),
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: _rateColor(rate),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      context.tr(
                        'من الجرعات أُخذت (${report.taken} من ${report.expected})',
                        'of doses taken (${report.taken} of ${report.expected})',
                      ),
                      style: TextStyle(color: ShifaColors.textSecondary),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: rate / 100,
                minHeight: 8,
                color: _rateColor(rate),
                backgroundColor: ShifaColors.border,
              ),
            ),
            const SizedBox(height: ShifaSpacing.sm),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                StatusChip(
                  label: context.tr(
                    'أُخذت: ${report.taken}',
                    'Taken: ${report.taken}',
                  ),
                  color: ShifaColors.success,
                ),
                StatusChip(
                  label: context.tr(
                    'تخطيت: ${report.skipped}',
                    'Skipped: ${report.skipped}',
                  ),
                  color: ShifaColors.warning,
                ),
                StatusChip(
                  label: context.tr(
                    'لم تُسجَّل: ${report.missed}',
                    'Not recorded: ${report.missed}',
                  ),
                  color: ShifaColors.textSecondary,
                ),
              ],
            ),
            const SizedBox(height: ShifaSpacing.md),
            for (final m in report.medicines)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            m.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Text(
                          ltr('${m.taken}/${m.expected} · ${m.rate}%'),
                          style: TextStyle(
                            color: ShifaColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: m.rate / 100,
                        minHeight: 5,
                        color: _rateColor(m.rate),
                        backgroundColor: ShifaColors.border,
                      ),
                    ),
                  ],
                ),
              ),
            Text(
              context.tr(
                '"لم تُسجَّل" تعني جرعات لم تضغط عليها "أخذتها" ولا "تخطي".',
                '"Not recorded" means doses you marked neither taken nor skipped.',
              ),
              style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

class _OtherSection extends StatelessWidget {
  const _OtherSection({required this.report});

  final HealthReport report;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          Icons.dashboard_outlined,
          context.tr('وأيضًا', 'Also'),
        ),
        _OtherRow(
          icon: Icons.vaccines_outlined,
          title: context.tr('تطعيمات الأطفال', 'Children\'s vaccines'),
          value: report.children == 0
              ? context.tr('لم تُضف أطفالًا', 'No children added')
              : context.tr(
                  'متأخرة: ${report.vaccinesOverdue} · مستحقة: ${report.vaccinesDue}',
                  'Overdue: ${report.vaccinesOverdue} · Due: ${report.vaccinesDue}',
                ),
          alert: report.vaccinesOverdue > 0,
          route: AppRoutes.patientVaccinations,
        ),
        _OtherRow(
          icon: Icons.medical_services_outlined,
          title: context.tr('صندوق أدويتي', 'My medicine box'),
          value: report.homeTotal == 0
              ? context.tr('فارغ', 'Empty')
              : context.tr(
                  'منتهية: ${report.homeExpired} · تنتهي قريبًا: ${report.homeSoon}',
                  'Expired: ${report.homeExpired} · Expiring soon: ${report.homeSoon}',
                ),
          alert: report.homeExpired > 0,
          route: AppRoutes.patientHomeMedicines,
        ),
        _OtherRow(
          icon: Icons.receipt_long_outlined,
          title: context.tr('طلباتي هذا الشهر', 'My orders this month'),
          value: context.tr(
            'طلبات: ${report.ordersPlaced} · مكتملة: ${report.ordersCompleted}',
            'Placed: ${report.ordersPlaced} · Completed: ${report.ordersCompleted}',
          ),
          route: AppRoutes.patientOrders,
        ),
      ],
    ),
  );
}

class _OtherRow extends StatelessWidget {
  const _OtherRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.route,
    this.alert = false,
  });

  final IconData icon;
  final String title;
  final String value;
  final String route;
  final bool alert;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    leading: Icon(icon, color: alert ? ShifaColors.warning : ShifaColors.primary),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
    subtitle: Text(value),
    trailing: Icon(
      context.isArabic ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
      color: ShifaColors.textSecondary,
    ),
    onTap: () => Navigator.of(context).pushNamed(route),
  );
}
