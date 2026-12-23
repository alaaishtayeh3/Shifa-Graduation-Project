import 'package:flutter/material.dart';

import '../l10n/app_locale.dart';
import 'assistant_answer.dart' show Bilingual;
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
    this.homeMedicineId,
    this.medicineId,
    this.availableOffers,
    this.lowestPrice,
    this.childId,
    this.childName,
    this.vaccine,
    this.dose,
    this.dueDate,
    this.overdueCount,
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
    homeMedicineId: json['homeMedicineId'] is num
        ? (json['homeMedicineId'] as num).toInt()
        : null,
    medicineId: json['medicineId'] is num
        ? (json['medicineId'] as num).toInt()
        : null,
    availableOffers: json['availableOffers'] is num
        ? (json['availableOffers'] as num).toInt()
        : null,
    lowestPrice: json['lowestPrice'] is num
        ? (json['lowestPrice'] as num).toDouble()
        : null,
    childId: json['childId'] is num ? (json['childId'] as num).toInt() : null,
    childName: asStringOrNull(json['childName']),
    vaccine: json['vaccine'] is Map<String, dynamic>
        ? Bilingual.fromJson(json['vaccine'])
        : null,
    dose: json['dose'] is Map<String, dynamic>
        ? Bilingual.fromJson(json['dose'])
        : null,
    dueDate: asStringOrNull(json['dueDate']),
    overdueCount: json['overdueCount'] is num
        ? (json['overdueCount'] as num).toInt()
        : null,
  );

  final String type;

  /// `urgent`, `warning` or `info`.
  final String severity;
  final int scheduleId;
  final String medicineName;
  final int? daysLeft;
  final int? dosesRemaining;
  final String? time;

  /// Set for the alerts about the home medicine box.
  final int? homeMedicineId;

  /// Set for "now available" alerts.
  final int? medicineId;
  final int? availableOffers;
  final double? lowestPrice;

  /// Set for the vaccination alerts.
  final int? childId;
  final String? childName;
  final Bilingual? vaccine;
  final Bilingual? dose;
  final String? dueDate;
  final int? overdueCount;

  bool get isAboutVaccines => type == 'vaccine_overdue' || type == 'vaccine_due';
  bool get isAboutHomeBox => type == 'medicine_expired' || type == 'medicine_expiring';
  bool get isAvailability => type == 'medicine_available';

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
    'medicine_expired' => context.tr(
      'انتهت صلاحية $medicineName في صندوق أدويتك. لا تستعمله، وتخلّص منه بأمان.',
      '$medicineName in your medicine box has expired. Do not use it, and dispose of it safely.',
    ),
    'medicine_expiring' =>
      (daysLeft ?? 0) <= 0
          ? context.tr(
              'تنتهي صلاحية $medicineName اليوم.',
              '$medicineName expires today.',
            )
          : context.tr(
              'تنتهي صلاحية $medicineName بعد $daysLeft يوم/أيام.',
              '$medicineName expires in $daysLeft day(s).',
            ),
    'medicine_available' => context.tr(
      'توفّر $medicineName الآن لدى ${availableOffers ?? 1} صيدلية${lowestPrice == null ? '' : '، بدءًا من ${lowestPrice!.toStringAsFixed(2)} ₪'}.',
      '$medicineName is now in stock at ${availableOffers ?? 1} pharmac${(availableOffers ?? 1) == 1 ? 'y' : 'ies'}${lowestPrice == null ? '' : ', from ${lowestPrice!.toStringAsFixed(2)} ₪'}.',
    ),
    'vaccine_overdue' => _vaccineOverdue(context),
    'vaccine_due' => _vaccineDue(context),
    _ => medicineName,
  };

  String _vaccineOverdue(BuildContext context) {
    final name = childName ?? '';
    final shot = vaccine?.pick(context.isArabic) ?? '';
    final count = overdueCount ?? 1;
    return count > 1
        ? context.tr(
            'لدى $name $count جرعات تطعيم متأخرة، أولها $shot. راجعوا مركز الأمومة والطفولة.',
            '$name has $count overdue vaccine doses, starting with $shot. Visit your child health centre.',
          )
        : context.tr(
            'جرعة $shot لـ$name متأخرة. راجعوا مركز الأمومة والطفولة.',
            "$name's $shot dose is overdue. Visit your child health centre.",
          );
  }

  String _vaccineDue(BuildContext context) {
    final name = childName ?? '';
    final shot = vaccine?.pick(context.isArabic) ?? '';
    final days = daysLeft ?? 0;
    if (days <= 0) {
      return context.tr(
        'موعد تطعيم $name ($shot) مستحق الآن.',
        "$name's $shot vaccine is due now.",
      );
    }
    return context.tr(
      'موعد تطعيم $name ($shot) بعد $days يوم/أيام، في ${ltr(dueDate ?? '')}.',
      "$name's $shot vaccine is due in $days day(s), on ${dueDate ?? ''}.",
    );
  }

  Color get color => switch (severity) {
    'urgent' => ShifaColors.error,
    'warning' => ShifaColors.warning,
    _ => ShifaColors.info,
  };

  IconData get icon => switch (type) {
    'out_of_supply' || 'low_supply' => Icons.inventory_2_outlined,
    'missed_dose' => Icons.alarm_off_outlined,
    'medicine_expired' || 'medicine_expiring' => Icons.event_busy_outlined,
    'medicine_available' => Icons.notifications_active_outlined,
    'vaccine_overdue' || 'vaccine_due' => Icons.vaccines_outlined,
    _ => Icons.event_available_outlined,
  };
}
