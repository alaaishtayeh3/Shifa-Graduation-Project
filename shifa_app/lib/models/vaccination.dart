import 'assistant_answer.dart' show Bilingual;
import 'json_helpers.dart';

/// Where a dose stands today: given, overdue, due now or still ahead.
enum DoseStatus {
  done,
  overdue,
  due,
  upcoming;

  static DoseStatus parse(Object? value) => switch (value) {
    'done' => DoseStatus.done,
    'overdue' => DoseStatus.overdue,
    'due' => DoseStatus.due,
    _ => DoseStatus.upcoming,
  };
}

/// The next dose that needs attention, shown on a child's card.
class NextDose {
  const NextDose({
    required this.code,
    required this.vaccine,
    required this.dose,
    required this.dueDate,
    required this.status,
  });

  factory NextDose.fromJson(Map<String, dynamic> json) => NextDose(
    code: asString(json['code']),
    vaccine: Bilingual.fromJson(json['vaccine']),
    dose: Bilingual.fromJson(json['dose']),
    dueDate: asString(json['dueDate']),
    status: DoseStatus.parse(json['status']),
  );

  final String code;
  final Bilingual vaccine;
  final Bilingual dose;
  final String dueDate;
  final DoseStatus status;
}

class VaccinationSummary {
  const VaccinationSummary({
    required this.total,
    required this.done,
    required this.overdue,
    this.next,
  });

  factory VaccinationSummary.fromJson(Object? json) {
    final map = json is Map<String, dynamic> ? json : const <String, dynamic>{};
    return VaccinationSummary(
      total: asInt(map['total']),
      done: asInt(map['done']),
      overdue: asInt(map['overdue']),
      next: map['next'] is Map<String, dynamic>
          ? NextDose.fromJson(map['next'] as Map<String, dynamic>)
          : null,
    );
  }

  final int total;
  final int done;
  final int overdue;
  final NextDose? next;

  double get progress => total == 0 ? 0 : done / total;
}

class Child {
  const Child({
    required this.id,
    required this.name,
    required this.birthDate,
    this.sex,
    this.summary = const VaccinationSummary(total: 0, done: 0, overdue: 0),
  });

  factory Child.fromJson(Map<String, dynamic> json) => Child(
    id: asInt(json['id']),
    name: asString(json['name']),
    birthDate: asString(json['birthDate']),
    sex: asStringOrNull(json['sex']),
    summary: VaccinationSummary.fromJson(json['summary']),
  );

  final int id;
  final String name;

  /// YYYY-MM-DD.
  final String birthDate;
  final String? sex;
  final VaccinationSummary summary;

  DateTime? get birth => DateTime.tryParse(birthDate);
}

class VaccineDose {
  const VaccineDose({
    required this.code,
    required this.vaccine,
    required this.dose,
    required this.dueMonths,
    required this.dueDate,
    required this.status,
    this.givenOn,
    this.note,
  });

  factory VaccineDose.fromJson(Map<String, dynamic> json) => VaccineDose(
    code: asString(json['code']),
    vaccine: Bilingual.fromJson(json['vaccine']),
    dose: Bilingual.fromJson(json['dose']),
    dueMonths: asInt(json['dueMonths']),
    dueDate: asString(json['dueDate']),
    status: DoseStatus.parse(json['status']),
    givenOn: asStringOrNull(json['givenOn']),
    note: asStringOrNull(json['note']),
  );

  final String code;
  final Bilingual vaccine;
  final Bilingual dose;
  final int dueMonths;
  final String dueDate;
  final DoseStatus status;
  final String? givenOn;
  final String? note;
}

/// A child's whole schedule, with a note on where the schedule comes from.
class VaccinationPlan {
  const VaccinationPlan({
    required this.child,
    required this.source,
    required this.official,
    required this.summary,
    required this.doses,
  });

  factory VaccinationPlan.fromJson(Map<String, dynamic> json) {
    final source = json['source'];
    return VaccinationPlan(
      child: Child.fromJson(json['child'] as Map<String, dynamic>),
      source: Bilingual.fromJson(source),
      official: source is Map<String, dynamic> && source['official'] == true,
      summary: VaccinationSummary.fromJson(json['summary']),
      doses: asMapList(json['doses']).map(VaccineDose.fromJson).toList(),
    );
  }

  final Child child;
  final Bilingual source;

  /// False while the schedule is a reference one, not the ministry's.
  final bool official;
  final VaccinationSummary summary;
  final List<VaccineDose> doses;
}
