class Medicine {
  const Medicine({
    required this.id,
    required this.name,
    required this.genericName,
    required this.strength,
    required this.category,
    required this.requiresPrescription,
    this.offerCount = 0,
  });

  factory Medicine.fromJson(Map<String, dynamic> json) => Medicine(
    id: json['id'].toString(),
    name: json['name'] as String,
    genericName: json['genericName'] as String,
    strength: json['strength'] as String,
    category: json['category'] as String,
    requiresPrescription: json['requiresPrescription'] as bool,
    offerCount: (json['offerCount'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String name;
  final String genericName;
  final String strength;
  final String category;
  final bool requiresPrescription;
  final int offerCount;

  /// The same shape [Medicine.fromJson] reads, for keeping on the device.
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'genericName': genericName,
    'strength': strength,
    'category': category,
    'requiresPrescription': requiresPrescription,
    'offerCount': offerCount,
  };
}

class PharmacyOffer {
  const PharmacyOffer({
    this.pharmacyId,
    required this.pharmacyName,
    required this.area,
    required this.price,
    required this.available,
  });

  /// Works for both `/medicines/:id/offers` rows and `/pharmacies` rows
  /// (which have no price or availability).
  factory PharmacyOffer.fromJson(Map<String, dynamic> json) => PharmacyOffer(
    pharmacyId: ((json['pharmacyId'] ?? json['id']) as num?)?.toInt(),
    pharmacyName: (json['pharmacyName'] ?? json['name']) as String,
    area: json['area'] as String,
    price: (json['price'] as num?)?.toDouble() ?? 0,
    available: json['available'] as bool? ?? true,
  );

  /// The pharmacy's id on the server. Needed to place an order.
  final int? pharmacyId;
  final String pharmacyName;
  final String area;
  final double price;
  final bool available;
}

/// A product that could be used in place of another, with what the pharmacies have of it.
class MedicineAlternative {
  const MedicineAlternative({
    required this.id,
    required this.name,
    required this.genericName,
    required this.strength,
    required this.category,
    required this.requiresPrescription,
    required this.availableOffers,
    this.lowestPrice,
  });

  factory MedicineAlternative.fromJson(Map<String, dynamic> json) =>
      MedicineAlternative(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
        genericName: json['genericName'] as String,
        strength: json['strength'] as String,
        category: json['category'] as String,
        requiresPrescription: json['requiresPrescription'] as bool? ?? false,
        availableOffers: (json['availableOffers'] as num?)?.toInt() ?? 0,
        lowestPrice: (json['lowestPrice'] as num?)?.toDouble(),
      );

  final int id;
  final String name;
  final String genericName;
  final String strength;
  final String category;
  final bool requiresPrescription;

  /// How many pharmacies have it in stock right now.
  final int availableOffers;
  final double? lowestPrice;

  bool get inStock => availableOffers > 0;

  /// The catalog entry, for opening the medicine's own page.
  Medicine toMedicine() => Medicine(
    id: '$id',
    name: name,
    genericName: genericName,
    strength: strength,
    category: category,
    requiresPrescription: requiresPrescription,
    offerCount: availableOffers,
  );
}
