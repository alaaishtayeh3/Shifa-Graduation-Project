class Medicine {
  const Medicine({
    required this.id,
    required this.name,
    required this.genericName,
    required this.strength,
    required this.category,
    required this.requiresPrescription,
  });

  final String id;
  final String name;
  final String genericName;
  final String strength;
  final String category;
  final bool requiresPrescription;
}

class PharmacyOffer {
  const PharmacyOffer({
    required this.pharmacyName,
    required this.area,
    required this.price,
    required this.available,
  });

  final String pharmacyName;
  final String area;
  final double price;
  final bool available;
}
