enum DonationStatus {
  pendingReview,
  underReview,
  preliminarilyAccepted,
  rejected,
}

extension DonationStatusLabel on DonationStatus {
  String get arabicLabel => switch (this) {
    DonationStatus.pendingReview => 'بانتظار المراجعة',
    DonationStatus.underReview => 'قيد المراجعة',
    DonationStatus.preliminarilyAccepted => 'مقبول مبدئيًا',
    DonationStatus.rejected => 'مرفوض',
  };
}

class MedicineDonation {
  const MedicineDonation({
    required this.medicineName,
    required this.strength,
    required this.form,
    required this.quantity,
    required this.expiryDate,
    required this.storageConditions,
    required this.notes,
    required this.approximateArea,
    required this.status,
    required this.submittedAt,
  });

  final String medicineName;
  final String strength;
  final String form;
  final String quantity;
  final DateTime expiryDate;
  final String storageConditions;
  final String notes;
  final String approximateArea;
  final DonationStatus status;
  final DateTime submittedAt;
}

class FamilyProfile {
  FamilyProfile({required this.name, required this.relationship});

  final String name;
  final String relationship;
  final List<MedicationPlan> medicationPlans = [];
  final List<MedicationLogEntry> log = [];
}

class MedicationPlan {
  MedicationPlan({
    required this.medicineName,
    required this.time,
    required this.instructions,
    required this.source,
  });

  final String medicineName;
  final String time;
  final String instructions;
  final String source;
  bool reminderSentInDemo = false;
  bool userConfirmedInDemo = false;
}

enum MedicationLogKind { simulatedReminderSent, userConfirmation }

class MedicationLogEntry {
  const MedicationLogEntry({
    required this.medicineName,
    required this.kind,
    required this.createdAt,
  });

  final String medicineName;
  final MedicationLogKind kind;
  final DateTime createdAt;
}
