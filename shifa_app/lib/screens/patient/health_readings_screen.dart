import 'package:flutter/material.dart';

import '../../app/app_routes.dart';

import '../../l10n/app_locale.dart';
import '../../models/health_reading.dart';
import '../../models/json_helpers.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin/admin_ui.dart' show FilterChips;
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

String kindLabel(BuildContext context, ReadingKind kind) => switch (kind) {
  ReadingKind.glucose => context.tr('السكر', 'Blood sugar'),
  ReadingKind.bloodPressure => context.tr('الضغط', 'Blood pressure'),
  ReadingKind.weight => context.tr('الوزن', 'Weight'),
  ReadingKind.heartRate => context.tr('النبض', 'Pulse'),
};

String readingUnit(BuildContext context, ReadingKind kind) => switch (kind) {
  ReadingKind.glucose => 'mg/dL',
  ReadingKind.bloodPressure => 'mmHg',
  ReadingKind.weight => context.tr('كغ', 'kg'),
  ReadingKind.heartRate => context.tr('نبضة/دقيقة', 'bpm'),
};

IconData readingKindIcon(ReadingKind kind) => switch (kind) {
  ReadingKind.glucose => Icons.water_drop_outlined,
  ReadingKind.bloodPressure => Icons.favorite_border_rounded,
  ReadingKind.weight => Icons.monitor_weight_outlined,
  ReadingKind.heartRate => Icons.monitor_heart_outlined,
};

String _number(double value) => value == value.roundToDouble()
    ? '${value.round()}'
    : value.toStringAsFixed(1);

String readingValue(HealthReading reading) =>
    reading.kind == ReadingKind.bloodPressure
    ? '${_number(reading.value)}/${_number(reading.value2 ?? 0)}'
    : _number(reading.value);

String _levelLabel(BuildContext context, ReadingLevel level) => switch (level) {
  ReadingLevel.low => context.tr('منخفض', 'Low'),
  ReadingLevel.normal => context.tr('طبيعي', 'Normal'),
  ReadingLevel.raised => context.tr(
    'أعلى من الطبيعي قليلًا',
    'Slightly raised',
  ),
  ReadingLevel.high => context.tr('مرتفع', 'High'),
  ReadingLevel.veryHigh => context.tr('مرتفع جدًا', 'Very high'),
};

Color _levelColor(ReadingLevel level) => switch (level) {
  ReadingLevel.normal => ShifaColors.success,
  ReadingLevel.raised => ShifaColors.warning,
  ReadingLevel.low || ReadingLevel.high => ShifaColors.error,
  ReadingLevel.veryHigh => ShifaColors.error,
};

String _contextLabel(BuildContext context, GlucoseContext value) =>
    switch (value) {
      GlucoseContext.fasting => context.tr('صائم', 'Fasting'),
      GlucoseContext.afterMeal => context.tr(
        'بعد الأكل بساعتين',
        '2 hours after a meal',
      ),
      GlucoseContext.random => context.tr('عشوائي', 'Any time'),
    };

/// The usual adult range of each kind, shown under the chart. Weight has none.
String? _rangeText(BuildContext context, ReadingKind kind) => switch (kind) {
  ReadingKind.glucose => context.tr(
    'الطبيعي للبالغين: صائم 70–99، وبعد الأكل بساعتين أقل من 140 (mg/dL).',
    'Usual adult range: fasting 70–99, two hours after a meal under 140 (mg/dL).',
  ),
  ReadingKind.bloodPressure => context.tr(
    'الطبيعي للبالغين: أقل من 120/80. من 130/80 فما فوق يُعدّ مرتفعًا.',
    'Usual adult range: under 120/80. From 130/80 up counts as high.',
  ),
  ReadingKind.heartRate => context.tr(
    'النبض الطبيعي للبالغين في الراحة: 60–100 نبضة في الدقيقة.',
    'A usual resting adult pulse: 60–100 beats a minute.',
  ),
  ReadingKind.weight => null,
};

/// The band the chart shades as usual, or null.
(double, double)? _band(ReadingKind kind) => switch (kind) {
  ReadingKind.glucose => (70, 140),
  ReadingKind.bloodPressure => (60, 120),
  ReadingKind.heartRate => (60, 100),
  ReadingKind.weight => null,
};

/// Blood sugar, blood pressure, weight and pulse taken at home, with a chart.
class HealthReadingsScreen extends StatefulWidget {
  const HealthReadingsScreen({super.key});

  @override
  State<HealthReadingsScreen> createState() => _HealthReadingsScreenState();
}

class _HealthReadingsScreenState extends State<HealthReadingsScreen> {
  ReadingKind _kind = ReadingKind.glucose;
  int _days = 30;
  int _version = 0;

  void _refresh() => setState(() => _version++);

  Future<void> _add() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _AddReadingDialog(kind: _kind),
    );
    if (saved == true && mounted) {
      _refresh();
      showMessage(context, context.tr('تم حفظ القياس.', 'Reading saved.'));
    }
  }

  Future<void> _remove(HealthReading reading) async {
    final sure = await confirmAction(
      context,
      title: context.tr('حذف القياس', 'Delete the reading'),
      message: context.tr(
        'حذف قراءة ${readingValue(reading)} نهائيًا؟',
        'Delete the ${readingValue(reading)} reading for good?',
      ),
      confirmLabel: context.tr('حذف', 'Delete'),
    );
    if (!sure || !mounted) return;
    try {
      await HealthReadingsApi.delete(reading.id);
      if (mounted) _refresh();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('قياساتي الصحية', 'My health readings'),
    selectedIndex: 21,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('قياساتي الصحية', 'My health readings'),
          subtitle: context.tr(
            'سجّل السكر والضغط والوزن والنبض، وتابع تغيّرها مع الوقت لتعرضها على طبيبك.',
            'Record blood sugar, blood pressure, weight and pulse, and follow them over time to show your doctor.',
          ),
          trailing: Wrap(
            spacing: ShifaSpacing.sm,
            runSpacing: ShifaSpacing.xs,
            children: [
              OutlinedButton.icon(
                onPressed: () => Navigator.of(
                  context,
                ).pushNamed(AppRoutes.patientHealthReport),
                icon: const Icon(Icons.insert_chart_outlined_rounded),
                label: Text(context.tr('تقريري الشهري', 'Monthly report')),
              ),
              FilledButton.icon(
                onPressed: _add,
                icon: const Icon(Icons.add_rounded),
                label: Text(context.tr('إضافة قياس', 'Add a reading')),
              ),
            ],
          ),
        ),
        AuthGate(
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilterChips<ReadingKind>(
                options: {
                  for (final kind in ReadingKind.values)
                    kind: kindLabel(context, kind),
                },
                selected: _kind,
                onSelected: (kind) => setState(() => _kind = kind),
              ),
              const SizedBox(height: ShifaSpacing.xs),
              FilterChips<int>(
                options: {
                  7: context.tr('آخر 7 أيام', 'Last 7 days'),
                  30: context.tr('آخر 30 يومًا', 'Last 30 days'),
                  90: context.tr('آخر 90 يومًا', 'Last 90 days'),
                },
                selected: _days,
                onSelected: (days) => setState(() => _days = days),
              ),
              const SizedBox(height: ShifaSpacing.md),
              AsyncSection<HealthReadings>(
                key: ValueKey('readings-${_kind.code}-$_days-$_version'),
                load: () => HealthReadingsApi.list(kind: _kind, days: _days),
                builder: (context, data, _) => _body(context, data),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _body(BuildContext context, HealthReadings data) {
    final summary = data.summary[_kind];
    if (data.items.isEmpty || summary == null) {
      return EmptyState(
        icon: readingKindIcon(_kind),
        title: context.tr(
          'لا توجد قراءات ${kindLabel(context, _kind)} في هذه الفترة.',
          'No ${kindLabel(context, _kind).toLowerCase()} readings in this period.',
        ),
        message: context.tr(
          'أضف أول قراءة من جهاز القياس في بيتك.',
          'Add your first reading from your home device.',
        ),
        actionLabel: context.tr('إضافة قياس', 'Add a reading'),
        onAction: _add,
      );
    }
    final latest = summary.latest;
    final average = _kind == ReadingKind.bloodPressure
        ? '${_number(summary.average)}/${_number(summary.average2 ?? 0)}'
        : _number(summary.average);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (latest.level == ReadingLevel.veryHigh ||
            (latest.level == ReadingLevel.low &&
                latest.kind == ReadingKind.glucose))
          _UrgentCard(reading: latest),
        LayoutBuilder(
          builder: (context, constraints) {
            final tiles = [
              _StatTile(
                label: context.tr('آخر قراءة', 'Latest'),
                value: readingValue(latest),
                unit: readingUnit(context, _kind),
                level: latest.level,
              ),
              _StatTile(
                label: context.tr('المتوسط', 'Average'),
                value: average,
                unit: readingUnit(context, _kind),
              ),
              _StatTile(
                label: context.tr('عدد القراءات', 'Readings'),
                value: '${summary.count}',
              ),
              if (_kind != ReadingKind.weight)
                _StatTile(
                  label: context.tr('خارج الطبيعي', 'Outside the range'),
                  value: '${summary.outOfRange}',
                ),
            ];
            final columns = constraints.maxWidth >= 720 ? tiles.length : 2;
            final width =
                (constraints.maxWidth - ShifaSpacing.sm * (columns - 1)) /
                columns;
            return Wrap(
              spacing: ShifaSpacing.sm,
              runSpacing: ShifaSpacing.sm,
              children: [
                for (final tile in tiles) SizedBox(width: width, child: tile),
              ],
            );
          },
        ),
        const SizedBox(height: ShifaSpacing.md),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr('التغيّر مع الوقت', 'Over time'),
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: ShifaSpacing.sm),
              ReadingsChart(
                readings: data.items.reversed.toList(),
                kind: _kind,
              ),
              if (_rangeText(context, _kind) case final range?) ...[
                const SizedBox(height: ShifaSpacing.sm),
                Text(
                  range,
                  style: TextStyle(
                    color: ShifaColors.textSecondary,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: ShifaSpacing.md),
        SectionCard(
          padding: const EdgeInsets.symmetric(vertical: ShifaSpacing.xs),
          child: Column(
            children: [
              for (var i = 0; i < data.items.length; i++) ...[
                if (i > 0) Divider(height: 1, color: ShifaColors.border),
                _ReadingTile(
                  reading: data.items[i],
                  onDelete: () => _remove(data.items[i]),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        Text(
          context.tr(
            'هذه المقارنة لقراءة واحدة مع المدى المعتاد للبالغين، وليست تشخيصًا. الطبيب يحدد ما يناسبك، خاصة للأطفال والحوامل ومن عندهم أمراض مزمنة.',
            'Each reading is compared with the usual adult range. That is not a diagnosis: your doctor decides what fits you, especially for children, pregnancy and long-term conditions.',
          ),
          style: TextStyle(
            color: ShifaColors.textSecondary,
            fontSize: 12,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}

class _UrgentCard extends StatelessWidget {
  const _UrgentCard({required this.reading});

  final HealthReading reading;

  @override
  Widget build(BuildContext context) {
    final low = reading.level == ReadingLevel.low;
    return Padding(
      padding: const EdgeInsets.only(bottom: ShifaSpacing.md),
      child: SectionCard(
        color: ShifaColors.errorContainer,
        borderColor: ShifaColors.error.withValues(alpha: 0.4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.warning_amber_rounded, color: ShifaColors.error),
            const SizedBox(width: ShifaSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    low
                        ? context.tr(
                            'آخر قراءة سكر منخفضة (${readingValue(reading)})',
                            'Your latest blood sugar is low (${readingValue(reading)})',
                          )
                        : context.tr(
                            'آخر قراءة مرتفعة جدًا (${readingValue(reading)})',
                            'Your latest reading is very high (${readingValue(reading)})',
                          ),
                    style: TextStyle(
                      color: ShifaColors.error,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    low
                        ? context.tr(
                            'إن شعرت بدوخة أو تعرّق أو رجفة فتناول شيئًا سكريًا الآن، وأعد القياس، واطلب المساعدة إن لم تتحسن. للطوارئ اتصل بالإسعاف 101.',
                            'If you feel dizzy, sweaty or shaky, have something sugary now, measure again, and get help if it does not improve. In an emergency call an ambulance on 101.',
                          )
                        : context.tr(
                            'استرح خمس دقائق ثم أعد القياس. إن بقيت مرتفعة، أو كان معها ألم في الصدر أو ضيق نفس أو صداع شديد أو ضعف، فاتصل بالإسعاف 101 فورًا.',
                            'Rest for five minutes and measure again. If it stays this high, or comes with chest pain, shortness of breath, a severe headache or weakness, call an ambulance on 101 now.',
                          ),
                    style: TextStyle(
                      color: ShifaColors.textPrimary,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    this.unit,
    this.level,
  });

  final String label;
  final String value;
  final String? unit;
  final ReadingLevel? level;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12.5),
        ),
        const SizedBox(height: 6),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 4,
          children: [
            Text(
              ltr(value),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            if (unit != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  unit!,
                  style: TextStyle(
                    color: ShifaColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
        if (level case final level?) ...[
          const SizedBox(height: 6),
          StatusChip(
            label: _levelLabel(context, level),
            color: _levelColor(level),
          ),
        ],
      ],
    ),
  );
}

class _ReadingTile extends StatelessWidget {
  const _ReadingTile({required this.reading, required this.onDelete});

  final HealthReading reading;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final details = [
      ltr(reading.measuredAt.replaceFirst('T', ' ')),
      if (reading.context case final c?) _contextLabel(context, c),
      ?reading.note,
    ].join(' · ');
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: ShifaColors.primaryContainer,
        foregroundColor: ShifaColors.primary,
        child: Icon(readingKindIcon(reading.kind), size: 20),
      ),
      title: Wrap(
        spacing: ShifaSpacing.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '${ltr(readingValue(reading))} ${readingUnit(context, reading.kind)}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          if (reading.level case final level?)
            StatusChip(
              label: _levelLabel(context, level),
              color: _levelColor(level),
            ),
        ],
      ),
      subtitle: Text(
        details,
        style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12),
      ),
      trailing: IconButton(
        tooltip: context.tr('حذف', 'Delete'),
        onPressed: onDelete,
        icon: const Icon(Icons.delete_outline_rounded),
      ),
    );
  }
}

/// A line over time (oldest on the start side), with the usual range shaded.
/// Blood pressure draws both numbers, each with its name in the legend.
class ReadingsChart extends StatelessWidget {
  const ReadingsChart({super.key, required this.readings, required this.kind});

  /// Oldest first.
  final List<HealthReading> readings;
  final ReadingKind kind;

  static const _first = Color(0xFF16845B);
  static const _second = Color(0xFF257DE0);

  @override
  Widget build(BuildContext context) {
    final pressure = kind == ReadingKind.bloodPressure;
    final semantic = readings
        .map(
          (r) => '${r.measuredAt.replaceFirst('T', ' ')}: ${readingValue(r)}',
        )
        .join('، ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pressure)
          Wrap(
            spacing: ShifaSpacing.md,
            children: [
              _Legend(
                color: _first,
                label: context.tr('الانقباضي (الأعلى)', 'Systolic (top)'),
              ),
              _Legend(
                color: _second,
                label: context.tr('الانبساطي (الأسفل)', 'Diastolic (bottom)'),
              ),
            ],
          ),
        const SizedBox(height: ShifaSpacing.xs),
        Semantics(
          label: semantic,
          child: SizedBox(
            height: 200,
            // The chart reads oldest to newest left to right in both languages,
            // like the dates under it.
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: CustomPaint(
                painter: _ReadingsPainter(
                  readings: readings,
                  band: _band(kind),
                  pressure: pressure,
                  grid: ShifaColors.border,
                  bandColor: ShifaColors.success.withValues(alpha: 0.08),
                  // A painter has no inherited text style, so it gets the app's.
                  label: DefaultTextStyle.of(context).style
                      .copyWith(color: ShifaColors.textSecondary, fontSize: 11),
                  surface: ShifaColors.surface,
                ),
              ),
            ),
          ),
        ),
        if (readings.isNotEmpty)
          Directionality(
            textDirection: TextDirection.ltr,
            child: Padding(
              padding: const EdgeInsets.only(left: 36, top: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    readings.first.measuredAt.substring(5, 10),
                    style: TextStyle(
                      color: ShifaColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                  if (readings.length > 1)
                    Text(
                      readings.last.measuredAt.substring(5, 10),
                      style: TextStyle(
                        color: ShifaColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(
        label,
        style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12),
      ),
    ],
  );
}

class _ReadingsPainter extends CustomPainter {
  _ReadingsPainter({
    required this.readings,
    required this.band,
    required this.pressure,
    required this.grid,
    required this.bandColor,
    required this.label,
    required this.surface,
  });

  final List<HealthReading> readings;
  final (double, double)? band;
  final bool pressure;
  final Color grid;
  final Color bandColor;
  final TextStyle label;
  final Color surface;

  static const _axis = 36.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (readings.isEmpty) return;
    final values = [
      for (final r in readings) ...[
        r.value,
        if (pressure && r.value2 != null) r.value2!,
      ],
      if (band case (final low, final high)) ...[low, high],
    ];
    var low = values.reduce((a, b) => a < b ? a : b);
    var high = values.reduce((a, b) => a > b ? a : b);
    final pad = ((high - low) * 0.12).clamp(2.0, double.infinity);
    low = (low - pad).floorToDouble();
    high = (high + pad).ceilToDouble();

    final plot = Rect.fromLTRB(_axis, 6, size.width - 8, size.height - 6);
    double y(double v) => plot.bottom - (v - low) / (high - low) * plot.height;
    double x(int i) => readings.length == 1
        ? plot.center.dx
        : plot.left + i / (readings.length - 1) * plot.width;

    if (band case (final from, final to)) {
      canvas.drawRect(
        Rect.fromLTRB(plot.left, y(to), plot.right, y(from)),
        Paint()..color = bandColor,
      );
    }

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var step = 0; step <= 2; step++) {
      final value = low + (high - low) * step / 2;
      final dy = y(value);
      canvas.drawLine(Offset(plot.left, dy), Offset(plot.right, dy), gridPaint);
      final number = TextPainter(
        text: TextSpan(text: value.round().toString(), style: label),
        textDirection: TextDirection.ltr,
      )..layout();
      number.paint(canvas, Offset(0, dy - number.height / 2));
    }

    void series(double? Function(HealthReading) pick, Color color) {
      final points = <Offset>[
        for (var i = 0; i < readings.length; i++)
          if (pick(readings[i]) case final v?) Offset(x(i), y(v)),
      ];
      if (points.length > 1) {
        final path = Path()..moveTo(points.first.dx, points.first.dy);
        for (final p in points.skip(1)) {
          path.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..strokeWidth = 2
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round,
        );
      }
      for (final p in points) {
        canvas.drawCircle(p, 5, Paint()..color = surface);
        canvas.drawCircle(p, 4, Paint()..color = color);
      }
    }

    series((r) => r.value, ReadingsChart._first);
    if (pressure) series((r) => r.value2, ReadingsChart._second);
  }

  @override
  bool shouldRepaint(_ReadingsPainter old) =>
      old.readings != readings || old.grid != grid || old.surface != surface;
}

/// Asks for one reading of [kind].
class _AddReadingDialog extends StatefulWidget {
  const _AddReadingDialog({required this.kind});

  final ReadingKind kind;

  @override
  State<_AddReadingDialog> createState() => _AddReadingDialogState();
}

class _AddReadingDialogState extends State<_AddReadingDialog> {
  late ReadingKind _kind = widget.kind;
  GlucoseContext _context = GlucoseContext.fasting;
  final _value = TextEditingController();
  final _value2 = TextEditingController();
  final _note = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _value.dispose();
    _value2.dispose();
    _note.dispose();
    super.dispose();
  }

  double? _parse(String text) =>
      double.tryParse(text.trim().replaceAll('٫', '.').replaceAll(',', '.'));

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await HealthReadingsApi.add(
        kind: _kind,
        value: _parse(_value.text)!,
        value2: _kind == ReadingKind.bloodPressure
            ? _parse(_value2.text)
            : null,
        context: _kind == ReadingKind.glucose ? _context : null,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = errorText(context, error);
        });
      }
    }
  }

  String? _check(String? text, double low, double high) {
    final value = _parse(text ?? '');
    if (value == null) return context.tr('اكتب رقمًا', 'Enter a number');
    if (value < low || value > high) {
      return context.tr(
        'بين ${_number(low)} و${_number(high)}',
        'Between ${_number(low)} and ${_number(high)}',
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final pressure = _kind == ReadingKind.bloodPressure;
    final (low, high) = switch (_kind) {
      ReadingKind.glucose => (20.0, 600.0),
      ReadingKind.bloodPressure => (60.0, 260.0),
      ReadingKind.weight => (2.0, 350.0),
      ReadingKind.heartRate => (25.0, 250.0),
    };
    return AlertDialog(
      title: Text(context.tr('إضافة قياس', 'Add a reading')),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilterChips<ReadingKind>(
                  options: {
                    for (final kind in ReadingKind.values)
                      kind: kindLabel(context, kind),
                  },
                  selected: _kind,
                  onSelected: (kind) => setState(() => _kind = kind),
                ),
                const SizedBox(height: ShifaSpacing.md),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: const ValueKey('reading-value'),
                        controller: _value,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: pressure
                              ? context.tr('الرقم الأعلى', 'Top number')
                              : '${kindLabel(context, _kind)} (${readingUnit(context, _kind)})',
                          border: const OutlineInputBorder(),
                        ),
                        validator: (text) => _check(text, low, high),
                      ),
                    ),
                    if (pressure) ...[
                      const SizedBox(width: ShifaSpacing.sm),
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('reading-value2'),
                          controller: _value2,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textDirection: TextDirection.ltr,
                          decoration: InputDecoration(
                            labelText: context.tr(
                              'الرقم الأسفل',
                              'Bottom number',
                            ),
                            border: const OutlineInputBorder(),
                          ),
                          validator: (text) {
                            final problem = _check(text, 30, 160);
                            if (problem != null) return problem;
                            final top = _parse(_value.text);
                            if (top != null && _parse(text!)! >= top) {
                              return context.tr(
                                'أقل من الأعلى',
                                'Lower than the top',
                              );
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ],
                ),
                if (_kind == ReadingKind.glucose) ...[
                  const SizedBox(height: ShifaSpacing.sm),
                  Text(
                    context.tr('متى قست؟', 'When was it taken?'),
                    style: TextStyle(
                      color: ShifaColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  FilterChips<GlucoseContext>(
                    options: {
                      for (final c in GlucoseContext.values)
                        c: _contextLabel(context, c),
                    },
                    selected: _context,
                    onSelected: (c) => setState(() => _context = c),
                  ),
                ],
                const SizedBox(height: ShifaSpacing.sm),
                TextFormField(
                  controller: _note,
                  maxLength: 200,
                  decoration: InputDecoration(
                    labelText: context.tr(
                      'ملاحظة (اختياري)',
                      'Note (optional)',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                if (_error != null)
                  Text(_error!, style: TextStyle(color: ShifaColors.error)),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: Text(context.tr('إلغاء', 'Cancel')),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(context.tr('حفظ', 'Save')),
        ),
      ],
    );
  }
}
