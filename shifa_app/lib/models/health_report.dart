import 'health_reading.dart';
import 'json_helpers.dart';

Map<String, dynamic> _mapOf(Object? value) =>
    value is Map<String, dynamic> ? value : const {};

double? _doubleOrNull(Object? value) => value is num ? value.toDouble() : null;

/// One kind of reading (blood sugar, pressure, weight or pulse) over a month.
class ReportReadings {
  const ReportReadings({
    required this.kind,
    required this.count,
    required this.average,
    required this.min,
    required this.max,
    required this.outOfRange,
    required this.veryHigh,
    required this.low,
    this.average2,
    this.max2,
    this.change,
    this.byContext = const {},
  });

  factory ReportReadings.fromJson(ReadingKind kind, Map<String, dynamic> json) {
    final contexts = _mapOf(json['byContext']);
    return ReportReadings(
      kind: kind,
      count: asInt(json['count']),
      average: asDouble(json['average']),
      min: asDouble(json['min']),
      max: asDouble(json['max']),
      outOfRange: json['outOfRange'] is num ? asInt(json['outOfRange']) : null,
      veryHigh: asInt(json['veryHigh']),
      low: asInt(json['low']),
      average2: _doubleOrNull(json['average2']),
      max2: _doubleOrNull(json['max2']),
      change: _doubleOrNull(json['change']),
      byContext: {
        for (final entry in contexts.entries)
          ?GlucoseContext.parse(entry.key): (
            count: asInt(_mapOf(entry.value)['count']),
            average: asDouble(_mapOf(entry.value)['average']),
          ),
      },
    );
  }

  final ReadingKind kind;
  final int count;
  final double average;
  final double min;
  final double max;

  /// Readings outside the normal range; null for weight, which has none.
  final int? outOfRange;
  final int veryHigh;
  final int low;

  /// The lower (diastolic) number, for blood pressure only.
  final double? average2;
  final double? max2;

  /// Weight change from the first reading of the month to the last.
  final double? change;

  /// Blood sugar split by when it was taken.
  final Map<GlucoseContext, ({int count, double average})> byContext;
}

/// One medicine's doses in the month.
class ReportMedicine {
  const ReportMedicine({
    required this.name,
    required this.expected,
    required this.taken,
    required this.skipped,
    required this.missed,
    required this.rate,
  });

  factory ReportMedicine.fromJson(Map<String, dynamic> json) => ReportMedicine(
    name: asString(json['name']),
    expected: asInt(json['expected']),
    taken: asInt(json['taken']),
    skipped: asInt(json['skipped']),
    missed: asInt(json['missed']),
    rate: asInt(json['rate']),
  );

  final String name;
  final int expected;
  final int taken;
  final int skipped;
  final int missed;
  final int rate;
}

/// Something worth pointing out in the month, as the server picked it.
class ReportHighlight {
  const ReportHighlight({
    required this.level,
    required this.code,
    this.kind,
    this.count,
    this.of,
    this.rate,
    this.change,
  });

  factory ReportHighlight.fromJson(Map<String, dynamic> json) =>
      ReportHighlight(
        level: asString(json['level']),
        code: asString(json['code']),
        kind: json['kind'] == null ? null : ReadingKind.parse(json['kind']),
        count: json['count'] is num ? asInt(json['count']) : null,
        of: json['of'] is num ? asInt(json['of']) : null,
        rate: json['rate'] is num ? asInt(json['rate']) : null,
        change: _doubleOrNull(json['change']),
      );

  /// warning, attention, info or good.
  final String level;
  final String code;
  final ReadingKind? kind;
  final int? count;
  final int? of;
  final int? rate;
  final double? change;
}

/// A month of the patient's health: readings, doses, vaccines and more.
class HealthReport {
  const HealthReport({
    required this.month,
    required this.from,
    required this.to,
    required this.complete,
    required this.readings,
    required this.expected,
    required this.taken,
    required this.skipped,
    required this.missed,
    required this.rate,
    required this.medicines,
    required this.children,
    required this.vaccinesOverdue,
    required this.vaccinesDue,
    required this.homeTotal,
    required this.homeExpired,
    required this.homeSoon,
    required this.ordersPlaced,
    required this.ordersCompleted,
    required this.highlights,
  });

  factory HealthReport.fromJson(Map<String, dynamic> json) {
    final readings = _mapOf(json['readings']);
    final medicines = _mapOf(json['medicines']);
    final vaccines = _mapOf(json['vaccinations']);
    final home = _mapOf(json['homeBox']);
    final orders = _mapOf(json['orders']);
    return HealthReport(
      month: asString(json['month']),
      from: asString(json['from']),
      to: asString(json['to']),
      complete: json['complete'] == true,
      readings: {
        for (final kind in ReadingKind.values)
          if (readings[kind.code] is Map<String, dynamic>)
            kind: ReportReadings.fromJson(kind, readings[kind.code]),
      },
      expected: asInt(medicines['expected']),
      taken: asInt(medicines['taken']),
      skipped: asInt(medicines['skipped']),
      missed: asInt(medicines['missed']),
      rate: medicines['rate'] is num ? asInt(medicines['rate']) : null,
      medicines: [
        for (final item in (medicines['items'] as List? ?? const []))
          if (item is Map<String, dynamic>) ReportMedicine.fromJson(item),
      ],
      children: asInt(vaccines['children']),
      vaccinesOverdue: asInt(vaccines['overdue']),
      vaccinesDue: asInt(vaccines['due']),
      homeTotal: asInt(home['total']),
      homeExpired: asInt(home['expired']),
      homeSoon: asInt(home['soon']),
      ordersPlaced: asInt(orders['placed']),
      ordersCompleted: asInt(orders['completed']),
      highlights: [
        for (final item in (json['highlights'] as List? ?? const []))
          if (item is Map<String, dynamic>) ReportHighlight.fromJson(item),
      ],
    );
  }

  /// YYYY-MM.
  final String month;
  final String from;
  final String to;

  /// False for the current month, which is still running.
  final bool complete;
  final Map<ReadingKind, ReportReadings> readings;
  final int expected;
  final int taken;
  final int skipped;
  final int missed;

  /// Doses taken out of those due, in percent; null when none were due.
  final int? rate;
  final List<ReportMedicine> medicines;
  final int children;
  final int vaccinesOverdue;
  final int vaccinesDue;
  final int homeTotal;
  final int homeExpired;
  final int homeSoon;
  final int ordersPlaced;
  final int ordersCompleted;
  final List<ReportHighlight> highlights;

  bool get isEmpty => readings.isEmpty && expected == 0;
}

/// The written summary of a month: by the AI model, or from the numbers.
class ReportSummary {
  const ReportSummary({required this.text, required this.ai});

  factory ReportSummary.fromJson(Map<String, dynamic> json) =>
      ReportSummary(text: asString(json['summary']), ai: json['ai'] == true);

  final String text;
  final bool ai;
}
