import 'package:flutter/material.dart';

import '../l10n/app_locale.dart';
import 'json_helpers.dart';
import '../theme_tokens.dart';

class Reminder {
  const Reminder({
    required this.id,
    this.medicineId,
    required this.medicineName,
    this.dosage,
    required this.startDate,
    this.endDate,
    this.dosesRemaining,
    this.notes,
    required this.active,
    required this.times,
  });

  factory Reminder.fromJson(Map<String, dynamic> json) => Reminder(
    id: asInt(json['id']),
    medicineId: json['medicineId'] is num
        ? (json['medicineId'] as num).toInt()
        : null,
    medicineName: asString(json['medicineName']),
    dosage: asStringOrNull(json['dosage']),
    startDate: asString(json['startDate']),
    endDate: asStringOrNull(json['endDate']),
    dosesRemaining: json['dosesRemaining'] is num
        ? (json['dosesRemaining'] as num).toInt()
        : null,
    notes: asStringOrNull(json['notes']),
    active: json['active'] != false,
    times: json['times'] is List
        ? (json['times'] as List).whereType<String>().toList()
        : const [],
  );

  final int id;
  final int? medicineId;
  final String medicineName;
  final String? dosage;

  /// YYYY-MM-DD
  final String startDate;
  final String? endDate;
  final int? dosesRemaining;
  final String? notes;
  final bool active;

  /// HH:MM, in order.
  final List<String> times;
}

/// One dose due on a day.
class TodayDose {
  const TodayDose({
    required this.scheduleId,
    required this.medicineName,
    this.dosage,
    required this.time,
    required this.status,
    required this.overdue,
  });

  factory TodayDose.fromJson(Map<String, dynamic> json) => TodayDose(
    scheduleId: asInt(json['scheduleId']),
    medicineName: asString(json['medicineName']),
    dosage: asStringOrNull(json['dosage']),
    time: asString(json['time']),
    status: asString(json['status']),
    overdue: json['overdue'] == true,
  );

  final int scheduleId;
  final String medicineName;
  final String? dosage;
  final String time;

  /// `pending`, `taken` or `skipped`.
  final String status;
  final bool overdue;
}

/// Something the patient should act on (low supply, a missed dose...).
class PatientAlert {
  const PatientAlert({
    required this.type,
    required this.severity,
    required this.scheduleId,
    required this.medicineName,
    this.daysLeft,
    this.dosesRemaining,
    this.time,
  });

  factory PatientAlert.fromJson(Map<String, dynamic> json) => PatientAlert(
    type: asString(json['type']),
    severity: asString(json['severity']),
    scheduleId: asInt(json['scheduleId']),
    medicineName: asString(json['medicineName']),
    daysLeft: json['daysLeft'] is num
        ? (json['daysLeft'] as num).toInt()
        : null,
    dosesRemaining: json['dosesRemaining'] is num
        ? (json['dosesRemaining'] as num).toInt()
        : null,
    time: asStringOrNull(json['time']),
  );

  final String type;

  /// `urgent`, `warning` or `info`.
  final String severity;
  final int scheduleId;
  final String medicineName;
  final int? daysLeft;
  final int? dosesRemaining;
  final String? time;

  /// The message shown to the patient.
  String message(BuildContext context) => switch (type) {
    'out_of_supply' => context.tr(
      'نفدت جرعات $medicineName. اشترِ عبوة جديدة.',
      'You have no doses of $medicineName left. Get a new pack.',
    ),
    'low_supply' => context.tr(
      'بقي من $medicineName ما يكفي ${daysLeft ?? 0} يوم/أيام تقريبًا ($dosesRemaining جرعة).',
      '$medicineName is running low: about ${daysLeft ?? 0} day(s) left ($dosesRemaining doses).',
    ),
    'missed_dose' => context.tr(
      'فاتتك جرعة $medicineName الساعة $time اليوم.',
      'You missed your $medicineName dose at $time today.',
    ),
    'course_ending' =>
      (daysLeft ?? 0) <= 0
          ? context.tr(
              'ينتهي كورس $medicineName اليوم.',
              'Your $medicineName course ends today.',
            )
          : context.tr(
              'ينتهي كورس $medicineName بعد $daysLeft يوم/أيام.',
              'Your $medicineName course ends in $daysLeft day(s).',
            ),
    _ => medicineName,
  };

  Color get color => switch (severity) {
    'urgent' => ShifaColors.error,
    'warning' => ShifaColors.warning,
    _ => ShifaColors.info,
  };

  IconData get icon => switch (type) {
    'out_of_supply' || 'low_supply' => Icons.inventory_2_outlined,
    'missed_dose' => Icons.alarm_off_outlined,
    _ => Icons.event_available_outlined,
  };
}
