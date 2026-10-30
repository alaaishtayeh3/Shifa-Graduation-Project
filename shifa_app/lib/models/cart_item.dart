import 'medicine.dart';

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

  CartItem copyWith({int? quantity}) => CartItem(
    medicine: medicine,
    unitPrice: unitPrice,
    pharmacyName: pharmacyName,
    pharmacyArea: pharmacyArea,
    quantity: quantity ?? this.quantity,
    pharmacyId: pharmacyId,
  );
}
