import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/medicine.dart';
import 'package:shifa_app/services/cart_store.dart';

void main() {
  final cart = CartStore.instance;
  const medicine = Medicine(
    id: 'medicine-1',
    name: 'Medicine One',
    genericName: 'Generic One',
    strength: '10 mg',
    category: 'Example',
    requiresPrescription: false,
  );

  setUp(() {
    for (final item in cart.items) {
      cart.remove(item);
    }
  });

  test('does not add an unavailable offer', () {
    final added = cart.addOrIncrement(
      medicine: medicine,
      offer: _offer(
        name: 'Pharmacy A',
        area: 'Ramallah',
        price: 5,
        available: false,
      ),
    );

    expect(added, isFalse);
    expect(cart.items, isEmpty);
    expect(cart.itemCount, 0);
  });

  test('increments quantity instead of duplicating the same line', () {
    final firstAdd = cart.addOrIncrement(
      medicine: medicine,
      offer: _offer(name: 'Pharmacy A', area: 'Ramallah', price: 5),
    );
    final secondAdd = cart.addOrIncrement(
      medicine: medicine,
      offer: _offer(name: 'Pharmacy A', area: 'Ramallah', price: 6),
    );

    expect(firstAdd, isTrue);
    expect(secondAdd, isFalse);
    expect(cart.items, hasLength(1));
    expect(cart.items.single.quantity, 2);
    expect(cart.items.single.unitPrice, 5);
  });

  test(
    'keeps the same medicine as separate lines for different pharmacies',
    () {
      cart.addOrIncrement(
        medicine: medicine,
        offer: _offer(name: 'Pharmacy A', area: 'Ramallah', price: 5),
      );
      cart.addOrIncrement(
        medicine: medicine,
        offer: _offer(name: 'Pharmacy B', area: 'Al-Bireh', price: 7),
      );

      expect(cart.items, hasLength(2));
      expect(
        cart.items.map((item) => item.pharmacyName),
        orderedEquals(['Pharmacy A', 'Pharmacy B']),
      );
    },
  );

  test(
    'updates quantity, computes subtotals and total, then removes a line',
    () {
      cart.addOrIncrement(
        medicine: medicine,
        offer: _offer(name: 'Pharmacy A', area: 'Ramallah', price: 4.5),
      );
      cart.addOrIncrement(
        medicine: _secondMedicine,
        offer: _offer(name: 'Pharmacy A', area: 'Ramallah', price: 2),
      );
      cart.addOrIncrement(
        medicine: medicine,
        offer: _offer(name: 'Pharmacy B', area: 'Nablus', price: 6),
      );

      final firstLine = cart.items.first;
      cart.setQuantity(firstLine, 3);

      expect(
        cart.subtotalForPharmacy(
          pharmacyName: 'Pharmacy A',
          pharmacyArea: 'Ramallah',
        ),
        15.5,
      );
      expect(
        cart.subtotalForPharmacy(
          pharmacyName: 'Pharmacy B',
          pharmacyArea: 'Nablus',
        ),
        6,
      );
      expect(cart.total, 21.5);
      expect(cart.itemCount, 5);

      final secondLine = cart.items.firstWhere(
        (item) => item.medicine.id == _secondMedicine.id,
      );
      cart.remove(secondLine);

      expect(cart.items, hasLength(2));
      expect(cart.total, 19.5);
    },
  );
}

const _secondMedicine = Medicine(
  id: 'medicine-2',
  name: 'Medicine Two',
  genericName: 'Generic Two',
  strength: '20 mg',
  category: 'Example',
  requiresPrescription: false,
);

PharmacyOffer _offer({
  required String name,
  required String area,
  required double price,
  bool available = true,
}) => PharmacyOffer(
  pharmacyName: name,
  area: area,
  price: price,
  available: available,
);
