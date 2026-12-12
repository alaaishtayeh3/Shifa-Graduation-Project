import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/medicine.dart';

/// Favorite pharmacies and medicines, kept on this device only.
class FavoritesStore extends ChangeNotifier {
  FavoritesStore._();

  static final FavoritesStore instance = FavoritesStore._();

  static const _pharmaciesKey = 'shifa.favorite_pharmacies';
  static const _medicinesKey = 'shifa.favorite_medicines';

  final Set<int> _pharmacies = {};
  final Map<String, Medicine> _medicines = {};

  bool hasPharmacy(int id) => _pharmacies.contains(id);
  bool hasMedicine(String id) => _medicines.containsKey(id);
  List<Medicine> get medicines => List.unmodifiable(_medicines.values);

  Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _pharmacies
        ..clear()
        ..addAll(
          (prefs.getStringList(_pharmaciesKey) ?? const [])
              .map(int.tryParse)
              .whereType<int>(),
        );
      _medicines.clear();
      for (final raw in prefs.getStringList(_medicinesKey) ?? const []) {
        final medicine = Medicine.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
        _medicines[medicine.id] = medicine;
      }
    } catch (_) {
      // Start with no favorites rather than fail.
    }
    notifyListeners();
  }

  Future<void> togglePharmacy(int id) async {
    if (!_pharmacies.remove(id)) _pharmacies.add(id);
    notifyListeners();
    await _save();
  }

  Future<void> toggleMedicine(Medicine medicine) async {
    if (_medicines.remove(medicine.id) == null) {
      _medicines[medicine.id] = medicine;
    }
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_pharmaciesKey, [
        for (final id in _pharmacies) '$id',
      ]);
      await prefs.setStringList(_medicinesKey, [
        for (final m in _medicines.values) jsonEncode(m.toJson()),
      ]);
    } catch (_) {
      // The choice still applies for this run.
    }
  }
}
