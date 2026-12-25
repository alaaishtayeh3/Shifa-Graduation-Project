import 'json_helpers.dart';

/// What was measured. The names match the server's.
enum ReadingKind {
  glucose('glucose'),
  bloodPressure('blood_pressure'),
  weight('weight'),
  heartRate('heart_rate');

  const ReadingKind(this.code);
  final String code;

  static ReadingKind parse(Object? value) => values.firstWhere(
    (k) => k.code == value,
    orElse: () => ReadingKind.glucose,
  );
}

/// How one reading compares with the usual adult range. Null for weight.
enum ReadingLevel {
  low,
  normal,
  raised,
  high,
  veryHigh;

  static ReadingLevel? parse(Object? value) => switch (value) {
    'low' => ReadingLevel.low,
    'normal' => ReadingLevel.normal,
    'raised' => ReadingLevel.raised,
    'high' => ReadingLevel.high,
    'very_high' => ReadingLevel.veryHigh,
    _ => null,
  };
}

/// When a blood sugar reading was taken, which changes what is normal.
enum GlucoseContext {
  fasting('fasting'),
  afterMeal('after_meal'),
  random('random');

  const GlucoseContext(this.code);
  final String code;

  static GlucoseContext? parse(Object? value) {
    for (final c in values) {
      if (c.code == value) return c;
    }
    return null;
  }
}

/// One reading taken at home.
class HealthReading {
  const HealthReading({
    required this.id,
    required this.kind,
    required this.value,
    required this.measuredAt,
    this.value2,
    this.context,
    this.note,
    this.level,
  });

  factory HealthReading.fromJson(Map<String, dynamic> json) => HealthReading(
    id: asInt(json['id']),
    kind: ReadingKind.parse(json['kind']),
    value: asDouble(json['value']),
    value2: json['value2'] is num ? (json['value2'] as num).toDouble() : null,
    context: GlucoseContext.parse(json['context']),
    note: asStringOrNull(json['note']),
    measuredAt: asString(json['measuredAt']),
    level: ReadingLevel.parse(json['level']),
  );

  final int id;
  final ReadingKind kind;

  /// Blood sugar in mg/dL, the top blood pressure number, kg, or beats a minute.
  final double value;

  /// The bottom blood pressure number.
  final double? value2;
  final GlucoseContext? context;
  final String? note;

  /// Local time, "YYYY-MM-DDTHH:MM".
  final String measuredAt;
  final ReadingLevel? level;

  DateTime? get time => DateTime.tryParse(measuredAt);
}

/// The figures for one kind over the period shown.
class ReadingSummary {
  const ReadingSummary({
    required this.count,
    required this.latest,
    required this.average,
    required this.outOfRange,
    this.average2,
  });

  factory ReadingSummary.fromJson(Map<String, dynamic> json) => ReadingSummary(
    count: asInt(json['count']),
    latest: HealthReading.fromJson(
      json['latest'] is Map<String, dynamic>
          ? json['latest'] as Map<String, dynamic>
          : const {},
    ),
    average: asDouble(json['average']),
    average2: json['average2'] is num
        ? (json['average2'] as num).toDouble()
        : null,
    outOfRange: asInt(json['outOfRange']),
  );

  final int count;
  final HealthReading latest;
  final double average;
  final double? average2;
  final int outOfRange;
}

class HealthReadings {
  const HealthReadings({
    required this.days,
    required this.items,
    required this.summary,
  });

  factory HealthReadings.fromJson(Map<String, dynamic> json) {
    final summary = <ReadingKind, ReadingSummary>{};
    final raw = json['summary'];
    if (raw is Map<String, dynamic>) {
      for (final MapEntry(:key, :value) in raw.entries) {
        if (value is Map<String, dynamic>) {
          summary[ReadingKind.parse(key)] = ReadingSummary.fromJson(value);
        }
      }
    }
    return HealthReadings(
      days: asInt(json['days'], 90),
      items: [
        for (final item in asMapList(json['items']))
          HealthReading.fromJson(item),
      ],
      summary: summary,
    );
  }

  final int days;

  /// Newest first.
  final List<HealthReading> items;
  final Map<ReadingKind, ReadingSummary> summary;
}
