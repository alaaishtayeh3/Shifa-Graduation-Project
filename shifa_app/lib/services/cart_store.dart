import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/cart_item.dart';
import '../models/medicine.dart';

/// The cart shared by patient pages. After [restore] it is also kept on the
/// device, so reloading the page does not empty it.
class CartStore extends ChangeNotifier {
  CartStore._([Iterable<CartItem> initialItems = const []])
    : _items = List<CartItem>.of(initialItems);

  static final CartStore instance = CartStore._();

  /// Creates an isolated in-memory store for the visual preview only.
  factory CartStore.preview(Iterable<CartItem> items) => CartStore._(items);

  final List<CartItem> _items;
  bool _persist = false;

  static const _key = 'shifa.cart';

  /// Brings back the saved cart and keeps saving it from now on.
  Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null) {
        final saved = [
          for (final row in jsonDecode(raw) as List)
            _fromJson(row as Map<String, dynamic>),
        ];
        // Anything added while loading stays.
        saved.removeWhere(
          (old) => _items.any(
            (item) =>
                item.medicine.id == old.medicine.id &&
                item.pharmacyName == old.pharmacyName &&
                item.pharmacyArea == old.pharmacyArea,
          ),
        );
        _items.insertAll(0, saved);
      }
    } catch (_) {
      // A damaged or unavailable store means starting with an empty cart.
    }
    _persist = true;
    notifyListeners();
  }

  void clear() {
    _items.clear();
    notifyListeners();
  }

  /// Stops saving and forgets what is in memory. For tests.
  @visibleForTesting
  void reset() {
    _persist = false;
    _items.clear();
  }

  @override
  void notifyListeners() {
    super.notifyListeners();
    if (_persist) unawaited(_save());
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode([
          for (final item in _items)
            {
              'medicine': item.medicine.toJson(),
              'unitPrice': item.unitPrice,
              'pharmacyName': item.pharmacyName,
              'pharmacyArea': item.pharmacyArea,
              'quantity': item.quantity,
              'pharmacyId': item.pharmacyId,
            },
        ]),
      );
    } catch (_) {
      // The cart still works for this run.
    }
  }

  static CartItem _fromJson(Map<String, dynamic> json) => CartItem(
    medicine: Medicine.fromJson(json['medicine'] as Map<String, dynamic>),
    unitPrice: (json['unitPrice'] as num).toDouble(),
    pharmacyName: json['pharmacyName'] as String,
    pharmacyArea: json['pharmacyArea'] as String,
    quantity: (json['quantity'] as num).toInt(),
    pharmacyId: (json['pharmacyId'] as num?)?.toInt(),
  );

  List<CartItem> get items => List.unmodifiable(_items);

  /// Counts units, so the badge reflects quantities as well as distinct lines.
  int get itemCount => _items.fold(0, (total, item) => total + item.quantity);

  double get total => _items.fold(0, (sum, item) => sum + item.lineTotal);

  double subtotalForPharmacy({
    int? pharmacyId,
    required String pharmacyName,
    required String pharmacyArea,
  }) {
    final identity = CartPharmacyIdentity(
      pharmacyId: pharmacyId,
      pharmacyName: pharmacyName,
      pharmacyArea: pharmacyArea,
    );
    return _items
        .where((item) => item.pharmacyIdentity == identity)
        .fold(0.0, (sum, item) => sum + item.lineTotal);
  }

  /// Returns true for a new line. Returns false for unavailable offers or when
  /// an existing medicine/pharmacy line is incremented at its saved price.
  bool addOrIncrement({
    required Medicine medicine,
    required PharmacyOffer offer,
  }) {
    if (!offer.available) return false;

    final index = _items.indexWhere(
      (item) =>
          item.medicine.id == medicine.id &&
          item.belongsToPharmacy(
            pharmacyId: offer.pharmacyId,
            pharmacyName: offer.pharmacyName,
            pharmacyArea: offer.area,
          ),
    );

    if (index >= 0) {
      _items[index] = _items[index].copyWith(
        quantity: _items[index].quantity + 1,
      );
      notifyListeners();
      return false;
    }

    _items.add(
      CartItem(
        medicine: medicine,
        unitPrice: offer.price,
        pharmacyName: offer.pharmacyName,
        pharmacyArea: offer.area,
        quantity: 1,
        pharmacyId: offer.pharmacyId,
      ),
    );
    notifyListeners();
    return true;
  }

  void setQuantity(CartItem item, int quantity) {
    if (quantity < 1) return;
    final index = _indexOf(item);
    if (index < 0) return;
    _items[index] = _items[index].copyWith(quantity: quantity);
    notifyListeners();
  }

  /// Removes every line of one pharmacy, after its order has been placed.
  void removePharmacy({
    int? pharmacyId,
    required String pharmacyName,
    required String pharmacyArea,
  }) {
    final before = _items.length;
    _items.removeWhere(
      (item) => item.belongsToPharmacy(
        pharmacyId: pharmacyId,
        pharmacyName: pharmacyName,
        pharmacyArea: pharmacyArea,
      ),
    );
    if (_items.length != before) notifyListeners();
  }

  void remove(CartItem item) {
    final index = _indexOf(item);
    if (index < 0) return;
    _items.removeAt(index);
    notifyListeners();
  }

  int _indexOf(CartItem target) => _items.indexWhere(
    (item) =>
        item.medicine.id == target.medicine.id &&
        item.pharmacyIdentity == target.pharmacyIdentity,
  );
}
