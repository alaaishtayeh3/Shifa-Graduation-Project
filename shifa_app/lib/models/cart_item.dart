import 'medicine.dart';

/// Stable cart identity for a pharmacy. ID-less preview lines fall back to
/// their display name and area, in a separate identity namespace.
class CartPharmacyIdentity {
  const CartPharmacyIdentity._({
    this.pharmacyId,
    this.pharmacyName,
    this.pharmacyArea,
  });

  factory CartPharmacyIdentity({
    required int? pharmacyId,
    required String pharmacyName,
    required String pharmacyArea,
  }) => pharmacyId == null
      ? CartPharmacyIdentity._(
          pharmacyName: pharmacyName,
          pharmacyArea: pharmacyArea,
        )
      : CartPharmacyIdentity._(pharmacyId: pharmacyId);

  final int? pharmacyId;
  final String? pharmacyName;
  final String? pharmacyArea;

  @override
  bool operator ==(Object other) =>
      other is CartPharmacyIdentity &&
      (pharmacyId != null || other.pharmacyId != null
          ? pharmacyId != null && pharmacyId == other.pharmacyId
          : pharmacyName == other.pharmacyName &&
                pharmacyArea == other.pharmacyArea);

  @override
  int get hashCode => pharmacyId != null
      ? Object.hash(CartPharmacyIdentity, pharmacyId)
      : Object.hash(CartPharmacyIdentity, pharmacyName, pharmacyArea);
}

/// A local cart line. The offer price is a snapshot of the price shown when
/// the user added the medicine.
class CartItem {
  const CartItem({
    required this.medicine,
    required this.unitPrice,
    required this.pharmacyName,
    required this.pharmacyArea,
    required this.quantity,
    this.pharmacyId,
  });

  final Medicine medicine;
  final int? pharmacyId;
  final double unitPrice;
  final String pharmacyName;
  final String pharmacyArea;
  final int quantity;

  double get lineTotal => unitPrice * quantity;

  CartPharmacyIdentity get pharmacyIdentity => CartPharmacyIdentity(
    pharmacyId: pharmacyId,
    pharmacyName: pharmacyName,
    pharmacyArea: pharmacyArea,
  );

  bool belongsToPharmacy({
    required int? pharmacyId,
    required String pharmacyName,
    required String pharmacyArea,
  }) =>
      pharmacyIdentity ==
      CartPharmacyIdentity(
        pharmacyId: pharmacyId,
        pharmacyName: pharmacyName,
        pharmacyArea: pharmacyArea,
      );

  CartItem copyWith({int? quantity}) => CartItem(
    medicine: medicine,
    unitPrice: unitPrice,
    pharmacyName: pharmacyName,
    pharmacyArea: pharmacyArea,
    quantity: quantity ?? this.quantity,
    pharmacyId: pharmacyId,
  );
}
