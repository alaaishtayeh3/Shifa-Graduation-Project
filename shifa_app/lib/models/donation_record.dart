import 'package:flutter/material.dart';

import '../l10n/app_locale.dart';
import 'json_helpers.dart';
import '../theme_tokens.dart';

/// A donation saved on the server.
class DonationRecord {
  const DonationRecord({
    required this.id,
    this.donorName,
    required this.medicineName,
    required this.strength,
    required this.form,
    required this.quantity,
    required this.expiryDate,
    this.storageConditions,
    this.notes,
    required this.approximateArea,
    required this.hasPhoto,
    required this.status,
    this.reviewNote,
    this.createdAt,
  });

  factory DonationRecord.fromJson(Map<String, dynamic> json) => DonationRecord(
    id: asInt(json['id']),
    donorName: asStringOrNull(json['donorName']),
    medicineName: asString(json['medicineName']),
    strength: asString(json['strength']),
    form: asString(json['form']),
    quantity: asString(json['quantity']),
    expiryDate: asString(json['expiryDate']),
    storageConditions: asStringOrNull(json['storageConditions']),
    notes: asStringOrNull(json['notes']),
    approximateArea: asString(json['approximateArea']),
    hasPhoto: json['hasPhoto'] == true,
    status: asString(json['status']),
    reviewNote: asStringOrNull(json['reviewNote']),
    createdAt: asDateTime(json['createdAt']),
  );

  final int id;
  final String? donorName;
  final String medicineName;
  final String strength;
  final String form;
  final String quantity;
  final String expiryDate;
  final String? storageConditions;
  final String? notes;
  final String approximateArea;
  final bool hasPhoto;

  /// `pending_review`, `under_review`, `preliminarily_accepted` or `rejected`.
  final String status;
  final String? reviewNote;
  final DateTime? createdAt;

  bool get canWithdraw => status == 'pending_review';
}

String donationStatusLabel(BuildContext context, String status) =>
    switch (status) {
      'pending_review' => context.tr('بانتظار المراجعة', 'Waiting for review'),
      'under_review' => context.tr('قيد المراجعة', 'Under review'),
      'preliminarily_accepted' => context.tr(
        'مقبول مبدئيًا',
        'Preliminarily accepted',
      ),
      'rejected' => context.tr('مرفوض', 'Rejected'),
      _ => status,
    };

Color donationStatusColor(String status) => switch (status) {
  'preliminarily_accepted' => ShifaColors.success,
  'rejected' => ShifaColors.error,
  'under_review' => ShifaColors.info,
  _ => ShifaColors.warning,
};
