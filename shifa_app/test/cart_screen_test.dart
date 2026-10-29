import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/app/app_router.dart';
import 'package:shifa_app/models/medicine.dart';
import 'package:shifa_app/services/cart_store.dart';
import 'package:shifa_app/widgets/navigation/patient_shell.dart';

void main() {
  testWidgets('mobile cart navigation opens the cart with added medicine', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final cart = CartStore.instance;
    for (final item in cart.items) {
      cart.remove(item);
    }

    const medicine = Medicine(
      id: 'cart-screen-test',
      name: 'Test medicine',
      genericName: 'Test generic',
      strength: '10 mg',
      category: 'Test',
      requiresPrescription: false,
    );
    cart.addOrIncrement(
      medicine: medicine,
      offer: const PharmacyOffer(
        pharmacyName: 'Test pharmacy',
        area: 'Ramallah',
        price: 5,
        available: true,
      ),
    );
    cart.addOrIncrement(
      medicine: const Medicine(
        id: 'cart-screen-test-second',
        name: 'Second test medicine',
        genericName: 'Second generic',
        strength: '20 mg',
        category: 'Test',
        requiresPrescription: false,
      ),
      offer: const PharmacyOffer(
        pharmacyName: 'Other test pharmacy',
        area: 'Nablus',
        price: 3,
        available: true,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: const PatientShell(
          title: 'Home',
          selectedIndex: 0,
          child: Text('Home content'),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.shopping_basket_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Test medicine'), findsOneWidget);
    expect(find.text('Test pharmacy'), findsOneWidget);
    expect(find.text('Second test medicine'), findsOneWidget);
    expect(find.text('Other test pharmacy'), findsOneWidget);
    expect(find.text('8.00 ₪'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add_circle_outline_rounded).first);
    await tester.pump();
    expect(find.text('2'), findsOneWidget);
    expect(find.text('13.00 ₪'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pump();
    expect(find.text('Test medicine'), findsNothing);
    expect(find.text('Second test medicine'), findsOneWidget);
    expect(find.text('3.00 ₪'), findsNWidgets(2));

    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pump();
    expect(find.text('Second test medicine'), findsNothing);
  });
}
