import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/app/app_router.dart';
import 'package:shifa_app/models/medicine.dart';
import 'package:shifa_app/screens/patient/cart_screen.dart';
import 'package:shifa_app/services/cart_store.dart';
import 'package:shifa_app/widgets/navigation/patient_shell.dart';

import 'support/test_support.dart';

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

  testWidgets(
    'cart groups fit desktop, tablet, and mobile in Arabic and English',
    (tester) async {
      final cart = CartStore.preview([]);
      cart.addOrIncrement(
        medicine: const Medicine(
          id: 'responsive-cart-item',
          name: 'Responsive medicine',
          genericName: 'Ingredient',
          strength: '10 mg',
          category: 'Test',
          requiresPrescription: false,
        ),
        offer: const PharmacyOffer(
          pharmacyName: 'Shifa Pharmacy',
          area: 'Ramallah',
          price: 12.5,
          available: true,
        ),
      );
      const sizes = [Size(390, 844), Size(800, 1024), Size(1280, 900)];

      for (final language in ['en', 'ar']) {
        for (final size in sizes) {
          await pumpScreen(
            tester,
            CartScreen(previewStore: cart),
            size: size,
            language: language,
          );

          expect(find.text('Responsive medicine'), findsOneWidget);
          expect(find.text('Shifa Pharmacy'), findsOneWidget);
          expect(find.byIcon(Icons.add_circle_outline_rounded), findsOneWidget);
          expect(
            Directionality.of(tester.element(find.text('Responsive medicine'))),
            language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          );
          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  testWidgets('cart renders same-label pharmacies as separate groups by ID', (
    tester,
  ) async {
    final cart = CartStore.preview([]);
    for (final (id, name, price, pharmacyId) in [
      ('same-a', 'First medicine', 5.0, 41),
      ('same-b', 'Second medicine', 3.0, 41),
      ('same-c', 'Third medicine', 11.0, 42),
    ]) {
      cart.addOrIncrement(
        medicine: Medicine(
          id: id,
          name: name,
          genericName: 'Ingredient',
          strength: '10 mg',
          category: 'Test',
          requiresPrescription: false,
        ),
        offer: PharmacyOffer(
          pharmacyId: pharmacyId,
          pharmacyName: 'Shared pharmacy name',
          area: 'Ramallah',
          price: price,
          available: true,
        ),
      );
    }

    await pumpScreen(
      tester,
      CartScreen(previewStore: cart),
      size: const Size(1280, 1000),
      language: 'en',
    );

    expect(find.text('Shared pharmacy name'), findsNWidgets(2));
    expect(find.text('First medicine'), findsOneWidget);
    expect(find.text('Second medicine'), findsOneWidget);
    expect(find.text('Third medicine'), findsOneWidget);
    expect(find.text('Place the order with this pharmacy'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
