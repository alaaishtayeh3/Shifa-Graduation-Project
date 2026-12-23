import 'package:flutter/foundation.dart';

import 'file_choice.dart';

/// The prescription the patient had read, waiting to be attached to the orders made from it.
///
/// Kept in memory only: a prescription is sensitive, so it is not saved on the device. If the
/// page is reloaded before checkout, the patient uploads it on the order page as usual.
class PendingPrescription extends ChangeNotifier {
  PendingPrescription._();

  static final PendingPrescription instance = PendingPrescription._();

  ChosenFile? _file;
  final Set<String> _medicineIds = {};

  ChosenFile? get file => _file;

  /// Remembers [file] for [medicineId]. A different file replaces the previous one.
  void attach(ChosenFile file, String medicineId) {
    if (!identical(_file, file)) {
      _file = file;
      _medicineIds.clear();
    }
    _medicineIds.add(medicineId);
    notifyListeners();
  }

  /// Whether an order with these medicines should get the file.
  bool coversAny(Iterable<String> medicineIds) =>
      _file != null && medicineIds.any(_medicineIds.contains);

  void clear() {
    _file = null;
    _medicineIds.clear();
    notifyListeners();
  }
}
