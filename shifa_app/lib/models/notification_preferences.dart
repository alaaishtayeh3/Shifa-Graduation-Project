import 'package:flutter/foundation.dart';

@immutable
class NotificationPreferences {
  const NotificationPreferences({
    required this.orderUpdates,
    required this.medicationReminders,
    required this.medicineAvailability,
    required this.promotions,
  });

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) =>
      NotificationPreferences(
        orderUpdates: _readBool(json['order_updates'], 'order_updates'),
        medicationReminders: _readBool(
          json['medication_reminders'],
          'medication_reminders',
        ),
        medicineAvailability: _readBool(
          json['medicine_availability'],
          'medicine_availability',
        ),
        promotions: _readBool(json['promotions'], 'promotions'),
      );

  final bool orderUpdates;
  final bool medicationReminders;
  final bool medicineAvailability;
  final bool promotions;

  NotificationPreferences copyWith({
    bool? orderUpdates,
    bool? medicationReminders,
    bool? medicineAvailability,
    bool? promotions,
  }) => NotificationPreferences(
    orderUpdates: orderUpdates ?? this.orderUpdates,
    medicationReminders: medicationReminders ?? this.medicationReminders,
    medicineAvailability: medicineAvailability ?? this.medicineAvailability,
    promotions: promotions ?? this.promotions,
  );

  Map<String, bool> toJson() => {
    'order_updates': orderUpdates,
    'medication_reminders': medicationReminders,
    'medicine_availability': medicineAvailability,
    'promotions': promotions,
  };

  static bool _readBool(Object? value, String field) {
    if (value is bool) return value;
    if (value == 1) return true;
    if (value == 0) return false;
    throw FormatException('$field must be a boolean');
  }
}
