import 'json_helpers.dart';

/// Where a stored medicine stands against its expiry date.
enum ExpiryStatus {
  ok,
  soon,
  expired;

  static ExpiryStatus parse(Object? value) => switch (value) {
    'expired' => ExpiryStatus.expired,
    'soon' => ExpiryStatus.soon,
    _ => ExpiryStatus.ok,
  };
}

/// One medicine kept at home.
class HomeMedicine {
  const HomeMedicine({
    required this.id,
    required this.name,
    required this.expiryDate,
    required this.status,
    required this.daysLeft,
    this.strength,
    this.quantity,
    this.notes,
    this.donatable = true,
  });

  factory HomeMedicine.fromJson(Map<String, dynamic> json) => HomeMedicine(
    id: asInt(json['id']),
    name: asString(json['name']),
    expiryDate: asString(json['expiryDate']),
    status: ExpiryStatus.parse(json['status']),
    daysLeft: asInt(json['daysLeft']),
    strength: asStringOrNull(json['strength']),
    quantity: asStringOrNull(json['quantity']),
    notes: asStringOrNull(json['notes']),
    donatable: json['donatable'] != false,
  );

  final int id;
  final String name;

  /// YYYY-MM-DD.
  final String expiryDate;
  final ExpiryStatus status;

  /// Negative once the medicine has expired.
  final int daysLeft;
  final String? strength;
  final String? quantity;
  final String? notes;
  final bool donatable;
}

class HomeMedicineBox {
  const HomeMedicineBox({
    required this.items,
    required this.expired,
    required this.soon,
  });

  factory HomeMedicineBox.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'] is Map<String, dynamic>
        ? json['summary'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return HomeMedicineBox(
      items: asMapList(json['items']).map(HomeMedicine.fromJson).toList(),
      expired: asInt(summary['expired']),
      soon: asInt(summary['soon']),
    );
  }

  final List<HomeMedicine> items;
  final int expired;
  final int soon;
}

/// A medicine the person asked to be told about.
class MedicineWatch {
  const MedicineWatch({
    required this.medicineId,
    required this.name,
    required this.available,
    required this.availableOffers,
    this.strength,
    this.lowestPrice,
  });

  factory MedicineWatch.fromJson(Map<String, dynamic> json) => MedicineWatch(
    medicineId: asInt(json['medicineId']),
    name: asString(json['name']),
    strength: asStringOrNull(json['strength']),
    available: json['available'] == true,
    availableOffers: asInt(json['availableOffers']),
    lowestPrice: json['lowestPrice'] is num
        ? (json['lowestPrice'] as num).toDouble()
        : null,
  );

  final int medicineId;
  final String name;
  final String? strength;
  final bool available;
  final int availableOffers;
  final double? lowestPrice;
}
