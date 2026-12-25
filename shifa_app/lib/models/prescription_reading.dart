import 'medicine.dart';

/// A catalogue product the server matched to one line of the prescription.
class PrescriptionMatch {
  const PrescriptionMatch({
    required this.medicine,
    required this.same,
    required this.availableCount,
    this.lowestPrice,
  });

  final Medicine medicine;

  /// The same medicine (name or ingredient, and strength); otherwise only related.
  final bool same;
  final int availableCount;
  final double? lowestPrice;

  factory PrescriptionMatch.fromJson(Map<String, dynamic> json) =>
      PrescriptionMatch(
        medicine: Medicine.fromJson({
          ...json,
          'genericName': json['genericName'] ?? '',
          'strength': json['strength'] ?? '',
          'category': json['category'] ?? '',
          'requiresPrescription': json['requiresPrescription'] == true,
        }),
        same: json['match'] == 'same',
        availableCount: (json['availableCount'] as num?)?.toInt() ?? 0,
        lowestPrice: (json['lowestPrice'] as num?)?.toDouble(),
      );
}

/// One medicine line read from the prescription.
class PrescriptionLine {
  const PrescriptionLine({
    required this.written,
    required this.name,
    required this.genericName,
    required this.strength,
    required this.form,
    required this.legible,
    required this.matches,
  });

  final String written;
  final String name;
  final String genericName;
  final String strength;
  final String form;
  final bool legible;
  final List<PrescriptionMatch> matches;

  /// What to show as the line's title: the name read, or what was written.
  String get title => name.isNotEmpty ? name : written;

  factory PrescriptionLine.fromJson(Map<String, dynamic> json) =>
      PrescriptionLine(
        written: json['written'] as String? ?? '',
        name: json['name'] as String? ?? '',
        genericName: json['genericName'] as String? ?? '',
        strength: json['strength'] as String? ?? '',
        form: json['form'] as String? ?? '',
        legible: json['legible'] == true,
        matches: [
          for (final m in (json['matches'] as List? ?? const []))
            if (m is Map<String, dynamic>) PrescriptionMatch.fromJson(m),
        ],
      );
}

class PrescriptionReading {
  const PrescriptionReading({
    required this.isPrescription,
    required this.lines,
    required this.notes,
    required this.confidence,
  });

  final bool isPrescription;
  final List<PrescriptionLine> lines;
  final String notes;
  final String confidence;

  factory PrescriptionReading.fromJson(Map<String, dynamic> json) =>
      PrescriptionReading(
        isPrescription: json['isPrescription'] == true,
        lines: [
          for (final l in (json['items'] as List? ?? const []))
            if (l is Map<String, dynamic>) PrescriptionLine.fromJson(l),
        ],
        notes: json['notes'] as String? ?? '',
        confidence: json['confidence'] as String? ?? 'low',
      );
}

class PrescriptionReply {
  const PrescriptionReply({
    required this.reading,
    required this.demo,
    required this.refused,
  });

  final PrescriptionReading? reading;
  final bool demo;
  final bool refused;

  factory PrescriptionReply.fromJson(Map<String, dynamic> json) =>
      PrescriptionReply(
        reading: json['reading'] is Map<String, dynamic>
            ? PrescriptionReading.fromJson(
                json['reading'] as Map<String, dynamic>,
              )
            : null,
        demo: json['demo'] == true,
        refused: json['refused'] == true,
      );
}
