import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/cart_item.dart';
import 'package:shifa_app/models/medicine.dart';
import 'package:shifa_app/screens/patient/checkout_screen.dart';
import 'package:shifa_app/screens/patient/order_detail_screen.dart';
import 'package:shifa_app/screens/patient/orders_screen.dart';
import 'package:shifa_app/services/cart_store.dart';
import 'package:shifa_app/services/file_choice.dart';

import 'support/test_support.dart';

CartItem _cartItem({int? pharmacyId = 1, bool prescription = false}) =>
    CartItem(
      medicine: Medicine(
        id: '5',
        name: 'أموكسيسيلين',
        genericName: 'Amoxicillin',
        strength: '500 ملغ',
        category: 'مضادات حيوية',
        requiresPrescription: prescription,
      ),
      unitPrice: 15,
      pharmacyName: 'صيدلية الأمل',
      pharmacyArea: 'رام الله',
      quantity: 2,
      pharmacyId: pharmacyId,
    );

void main() {
  group('orders list', () {
    testWidgets('asks a signed-out visitor to sign in', (tester) async {
      signedOut();
      FakeServer();
      await pumpScreen(tester, const OrdersScreen());
      expect(find.text('سجّل الدخول للمتابعة'), findsOneWidget);
      expect(find.text('إنشاء حساب'), findsOneWidget);
    });

    testWidgets('lists my orders with status, pharmacy and total', (
      tester,
    ) async {
      await signInAs('patient');
      FakeServer().on(
        'GET',
        '/orders',
        json: [
          {
            'id': 7,
            'status': 'awaiting_prescription',
            'fulfillment': 'pickup',
            'total': 30.0,
            'createdAt': '2026-10-30T10:00:00.000Z',
            'pharmacyName': 'صيدلية الأمل',
            'itemCount': 2,
          },
          {
            'id': 6,
            'status': 'completed',
            'fulfillment': 'delivery',
            'total': 22.5,
            'createdAt': '2026-10-29T10:00:00.000Z',
            'pharmacyName': 'صيدلية الشفاء',
            'itemCount': 1,
          },
        ],
      );
      await pumpScreen(tester, const OrdersScreen());
      expect(find.text('طلب رقم 7'), findsOneWidget);
      expect(find.text('بانتظار الوصفة'), findsOneWidget);
      expect(find.text('30.00 ₪'), findsOneWidget);
      expect(find.text('طلب رقم 6'), findsOneWidget);
      expect(find.text('مكتمل'), findsOneWidget);
      expect(find.text('توصيل'), findsOneWidget);
    });

    testWidgets('shows a friendly message when there are no orders', (
      tester,
    ) async {
      await signInAs('patient');
      FakeServer().on('GET', '/orders', json: []);
      await pumpScreen(tester, const OrdersScreen());
      expect(find.text('لا توجد طلبات بعد'), findsOneWidget);
    });

    testWidgets('shows the error and retries', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/orders', status: 500, json: {'error': 'boom'});
      await pumpScreen(tester, const OrdersScreen());
      expect(find.text('إعادة المحاولة'), findsOneWidget);

      server.on('GET', '/orders', json: []);
      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pumpAndSettle();
      expect(find.text('لا توجد طلبات بعد'), findsOneWidget);
    });

    testWidgets('a pharmacy manager cannot use the patient orders page', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      FakeServer();
      await pumpScreen(tester, const OrdersScreen());
      expect(
        find.text('هذه الصفحة غير متاحة لنوع حسابك الحالي.'),
        findsOneWidget,
      );
    });

    testWidgets('speaks English when the language is English', (tester) async {
      await signInAs('patient');
      FakeServer().on('GET', '/orders', json: []);
      await pumpScreen(tester, const OrdersScreen(), language: 'en');
      expect(find.text('No orders yet'), findsOneWidget);
      expect(find.text('لا توجد طلبات بعد'), findsNothing);
    });
  });

  group('order details', () {
    testWidgets('uploads a prescription for an order that is waiting for one', (
      tester,
    ) async {
      await signInAs('patient');
      var uploaded = false;
      final server = FakeServer()
        // Like the real server: once a prescription is uploaded, the order lists it.
        ..on(
          'GET',
          '/orders/7',
          builder: (_) => orderJson(
            status: 'awaiting_prescription',
            needsPrescription: true,
            prescriptions: uploaded ? [prescriptionJson()] : const [],
          ),
        )
        ..on(
          'POST',
          '/orders/7/prescription',
          status: 201,
          builder: (_) {
            uploaded = true;
            return orderJson(
              status: 'awaiting_prescription',
              needsPrescription: true,
              prescriptions: [prescriptionJson()],
            );
          },
        );
      FileChoice.pick = ({required bool allowPdf}) async =>
          ChosenFile(name: 'rx.pdf', bytes: Uint8List.fromList([1, 2, 3]));

      await pumpScreen(tester, const OrderDetailScreen(orderId: 7));
      expect(find.text('الوصفة الطبية'), findsOneWidget);
      expect(find.text('رفع الوصفة'), findsOneWidget);

      await tester.tap(find.text('رفع الوصفة'));
      await tester.pumpAndSettle();

      final upload = server.calls('POST', '/orders/7/prescription').single;
      expect(upload.headers['content-type'], startsWith('multipart/form-data'));
      final body = latin1.decode(upload.bodyBytes);
      expect(body, contains('filename="rx.pdf"'));
      expect(body, contains('application/pdf'));
      expect(upload.headers['Authorization'], 'Bearer test-token');
      // The order is loaded again afterwards, and the new prescription is listed.
      expect(server.calls('GET', '/orders/7').length, 2);
      expect(find.text('rx.png'), findsOneWidget);
      expect(find.text('قيد المراجعة'), findsOneWidget);
      // One prescription is already waiting, so no second upload button is offered.
      expect(find.text('رفع الوصفة'), findsNothing);
    });

    testWidgets(
      'shows why a prescription was rejected and offers a new upload',
      (tester) async {
        await signInAs('patient');
        FakeServer().on(
          'GET',
          '/orders/7',
          json: orderJson(
            status: 'awaiting_prescription',
            needsPrescription: true,
            prescriptions: [
              prescriptionJson(status: 'rejected', note: 'الصورة غير واضحة'),
            ],
          ),
        );
        await pumpScreen(tester, const OrderDetailScreen(orderId: 7));
        expect(find.textContaining('الصورة غير واضحة'), findsOneWidget);
        expect(find.text('رفع وصفة جديدة'), findsOneWidget);
      },
    );

    testWidgets('rejects a file that is too big before sending it', (
      tester,
    ) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on(
          'GET',
          '/orders/7',
          json: orderJson(
            status: 'awaiting_prescription',
            needsPrescription: true,
          ),
        );
      FileChoice.pick = ({required bool allowPdf}) async {
        FileChoice.check('huge.png', 6 * 1024 * 1024, allowPdf: allowPdf);
        return null;
      };
      await pumpScreen(tester, const OrderDetailScreen(orderId: 7));
      await tester.tap(find.text('رفع الوصفة'));
      await tester.pumpAndSettle();
      expect(find.textContaining('حجم الملف كبير'), findsOneWidget);
      expect(server.calls('POST', '/orders/7/prescription'), isEmpty);
    });

    testWidgets('cancels an order after asking to confirm', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/orders/7', json: orderJson(status: 'pending'))
        ..on('POST', '/orders/7/cancel', json: orderJson(status: 'cancelled'));
      await pumpScreen(tester, const OrderDetailScreen(orderId: 7));

      await tester.tap(find.widgetWithText(OutlinedButton, 'إلغاء الطلب'));
      await tester.pumpAndSettle();
      expect(find.text('هل تريد إلغاء هذا الطلب؟'), findsOneWidget);
      expect(server.calls('POST', '/orders/7/cancel'), isEmpty);

      await tester.tap(find.text('نعم، ألغِ الطلب'));
      await tester.pumpAndSettle();
      expect(server.calls('POST', '/orders/7/cancel').length, 1);
    });

    testWidgets('a cancelled order shows a notice and no cancel button', (
      tester,
    ) async {
      await signInAs('patient');
      FakeServer().on('GET', '/orders/7', json: orderJson(status: 'cancelled'));
      await pumpScreen(tester, const OrderDetailScreen(orderId: 7));
      expect(find.text('تم إلغاء هذا الطلب.'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'إلغاء الطلب'), findsNothing);
    });

    testWidgets(
      'an unexpected status is shown without claiming a progress stage',
      (tester) async {
        await signInAs('patient');
        FakeServer().on(
          'GET',
          '/orders/7',
          json: orderJson(status: 'server_extension'),
        );
        await pumpScreen(
          tester,
          const OrderDetailScreen(orderId: 7),
          language: 'en',
        );

        expect(find.text('server_extension'), findsOneWidget);
        expect(
          find.text(
            'Progress is unavailable for the unexpected order status: server_extension',
          ),
          findsOneWidget,
        );
        expect(
          find.byIcon(Icons.radio_button_unchecked_rounded),
          findsNWidgets(5),
        );
        expect(find.byIcon(Icons.radio_button_checked_rounded), findsNothing);
      },
    );

    testWidgets(
      'prescription waiting is separate and does not mark pending as active',
      (tester) async {
        await signInAs('patient');
        FakeServer().on(
          'GET',
          '/orders/7',
          json: orderJson(
            status: 'awaiting_prescription',
            needsPrescription: true,
          ),
        );
        await pumpScreen(
          tester,
          const OrderDetailScreen(orderId: 7),
          language: 'en',
        );

        expect(
          find.textContaining('waiting for your prescription'),
          findsOneWidget,
        );
        expect(
          find.byIcon(Icons.radio_button_unchecked_rounded),
          findsNWidgets(5),
        );
        expect(find.byIcon(Icons.radio_button_checked_rounded), findsNothing);
      },
    );

    testWidgets(
      'a rejected order has a terminal notice and no progress stages',
      (tester) async {
        await signInAs('patient');
        FakeServer().on(
          'GET',
          '/orders/7',
          json: orderJson(status: 'rejected'),
        );
        await pumpScreen(
          tester,
          const OrderDetailScreen(orderId: 7),
          language: 'en',
        );

        expect(
          find.textContaining('pharmacy rejected this order'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsNothing);
      },
    );

    testWidgets('a delivery order shows the area, the address and the fee', (
      tester,
    ) async {
      await signInAs('patient');
      FakeServer().on(
        'GET',
        '/orders/7',
        json: orderJson(
          status: 'out_for_delivery',
          fulfillment: 'delivery',
          deliveryArea: 'رام الله',
          deliveryAddress: 'شارع الإرسال 5',
          deliveryFee: 5,
          total: 35,
        ),
      );
      await pumpScreen(tester, const OrderDetailScreen(orderId: 7));
      expect(find.text('شارع الإرسال 5'), findsOneWidget);
      expect(find.text('رسوم التوصيل'), findsOneWidget);
      expect(find.text('35.00 ₪'), findsOneWidget);
      expect(find.text('في الطريق إليك'), findsWidgets);
    });

    testWidgets('rates a completed order', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/orders/7', json: orderJson(status: 'completed'))
        ..on(
          'PUT',
          '/orders/7/rating',
          status: 201,
          json: {'id': 1, 'stars': 4, 'comment': 'ممتاز'},
        );
      await pumpScreen(tester, const OrderDetailScreen(orderId: 7));

      await tester.tap(find.text('أضف تقييمًا'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.star_outline_rounded).at(3));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'ممتاز');
      await tester.tap(find.text('حفظ التقييم'));
      await tester.pumpAndSettle();

      final sent = server.jsonOf(
        server.calls('PUT', '/orders/7/rating').single,
      );
      expect(sent, {'stars': 4, 'comment': 'ممتاز'});
    });

    testWidgets('will not send a rating without stars', (tester) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on('GET', '/orders/7', json: orderJson(status: 'completed'));
      await pumpScreen(tester, const OrderDetailScreen(orderId: 7));
      await tester.tap(find.text('أضف تقييمًا'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حفظ التقييم'));
      await tester.pumpAndSettle();
      expect(find.text('اختر عدد النجوم أولًا.'), findsOneWidget);
      expect(server.calls('PUT', '/orders/7/rating'), isEmpty);
    });

    testWidgets('shows an existing rating and lets the patient delete it', (
      tester,
    ) async {
      await signInAs('patient');
      final server = FakeServer()
        ..on(
          'GET',
          '/orders/7',
          json: orderJson(
            status: 'completed',
            rating: {'id': 1, 'stars': 5, 'comment': 'رائع'},
          ),
        )
        ..on('DELETE', '/orders/7/rating', status: 204);
      await pumpScreen(tester, const OrderDetailScreen(orderId: 7));
      expect(find.text('رائع'), findsOneWidget);
      expect(find.text('أضف تقييمًا'), findsNothing);

      await tester.tap(find.text('حذف التقييم'));
      await tester.pumpAndSettle();
      expect(server.calls('DELETE', '/orders/7/rating').length, 1);
    });
  });

  group('checkout', () {
    testWidgets(
      'sends a pickup order and empties that pharmacy from the cart',
      (tester) async {
        await signInAs('patient');
        final cart = CartStore.preview([_cartItem()]);
        final server = FakeServer()
          ..on('GET', '/pharmacies/1', json: pharmacyJson())
          ..on('POST', '/orders', status: 201, json: orderJson(id: 9))
          ..on('GET', '/orders/9', json: orderJson(id: 9));
        await pumpScreen(tester, CheckoutScreen(items: cart.items, cart: cart));

        expect(find.text('30.00 ₪'), findsWidgets);
        await tester.tap(find.text('إرسال الطلب'));
        await tester.pumpAndSettle();

        final sent = server.jsonOf(server.calls('POST', '/orders').single);
        expect(sent['pharmacyId'], 1);
        expect(sent['fulfillment'], 'pickup');
        expect(sent['items'], [
          {'medicineId': 5, 'quantity': 2},
        ]);
        expect(sent.containsKey('deliveryAddress'), isFalse);
        expect(cart.items, isEmpty);
        // It moves on to the new order's page.
        expect(find.text('طلب رقم 9'), findsOneWidget);
      },
    );

    testWidgets(
      'a delivery order needs an area and an address, and adds the fee',
      (tester) async {
        await signInAs('patient');
        final cart = CartStore.preview([_cartItem()]);
        final server = FakeServer()
          ..on('GET', '/pharmacies/1', json: pharmacyJson())
          ..on(
            'POST',
            '/orders',
            status: 201,
            json: orderJson(
              id: 9,
              fulfillment: 'delivery',
              deliveryFee: 5,
              total: 35,
              deliveryArea: 'رام الله',
              deliveryAddress: 'شارع 1',
            ),
          )
          ..on('GET', '/orders/9', json: orderJson(id: 9));
        await pumpScreen(tester, CheckoutScreen(items: cart.items, cart: cart));

        await tester.tap(find.text('توصيل'));
        await tester.pumpAndSettle();

        // Nothing is sent while the area and address are empty.
        await tester.tap(find.text('إرسال الطلب'));
        await tester.pumpAndSettle();
        expect(find.text('اختر منطقة التوصيل.'), findsOneWidget);
        expect(find.text('أدخل عنوان التوصيل.'), findsOneWidget);
        expect(server.calls('POST', '/orders'), isEmpty);

        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('رام الله · 5.00 ₪').last);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'العنوان التفصيلي'),
          'شارع 1',
        );
        await tester.pump();
        expect(find.text('35.00 ₪'), findsOneWidget);

        await tester.tap(find.text('إرسال الطلب'));
        await tester.pumpAndSettle();
        final sent = server.jsonOf(server.calls('POST', '/orders').single);
        expect(sent['fulfillment'], 'delivery');
        expect(sent['deliveryArea'], 'رام الله');
        expect(sent['deliveryAddress'], 'شارع 1');
      },
    );

    testWidgets('delivery is switched off when the pharmacy does not deliver', (
      tester,
    ) async {
      await signInAs('patient');
      FakeServer().on(
        'GET',
        '/pharmacies/1',
        json: pharmacyJson(delivery: false, zones: const []),
      );
      await pumpScreen(
        tester,
        CheckoutScreen(
          items: [_cartItem()],
          cart: CartStore.preview([_cartItem()]),
        ),
      );
      expect(
        find.text('هذه الصيدلية لا تقدّم خدمة التوصيل حاليًا.'),
        findsOneWidget,
      );
      final delivery = tester.widget<SegmentedButton<String>>(
        find.byType(SegmentedButton<String>),
      );
      expect(
        delivery.segments.firstWhere((s) => s.value == 'delivery').enabled,
        isFalse,
      );
    });

    testWidgets('warns that a prescription will be needed', (tester) async {
      await signInAs('patient');
      FakeServer().on('GET', '/pharmacies/1', json: pharmacyJson());
      await pumpScreen(
        tester,
        CheckoutScreen(
          items: [_cartItem(prescription: true)],
          cart: CartStore.preview([]),
        ),
      );
      expect(find.textContaining('يتطلب وصفة'), findsOneWidget);
    });

    testWidgets('shows the server explanation when the order is refused', (
      tester,
    ) async {
      await signInAs('patient');
      final cart = CartStore.preview([_cartItem()]);
      FakeServer()
        ..on('GET', '/pharmacies/1', json: pharmacyJson())
        ..on(
          'POST',
          '/orders',
          status: 400,
          json: {'error': 'Only 1 of أموكسيسيلين left in this pharmacy'},
        );
      await pumpScreen(tester, CheckoutScreen(items: cart.items, cart: cart));
      await tester.tap(find.text('إرسال الطلب'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Only 1 of'), findsOneWidget);
      // The cart is untouched so the patient can fix the quantity.
      expect(cart.items, isNotEmpty);
    });

    testWidgets('lines that do not know their pharmacy cannot be ordered', (
      tester,
    ) async {
      await signInAs('patient');
      FakeServer();
      await pumpScreen(
        tester,
        CheckoutScreen(items: [_cartItem(pharmacyId: null)]),
      );
      expect(find.textContaining('تعذّر تحديد الصيدلية'), findsOneWidget);
      expect(find.text('إرسال الطلب'), findsNothing);
    });

    testWidgets('checkout is responsive and directional in both languages', (
      tester,
    ) async {
      const sizes = [Size(390, 844), Size(800, 1024), Size(1280, 900)];
      for (final language in ['en', 'ar']) {
        for (final size in sizes) {
          await signInAs('patient');
          FakeServer().on('GET', '/pharmacies/1', json: pharmacyJson());
          await pumpScreen(
            tester,
            CheckoutScreen(
              items: [_cartItem()],
              cart: CartStore.preview([_cartItem()]),
            ),
            size: size,
            language: language,
          );

          final fulfillment = find.byType(SegmentedButton<String>);
          expect(fulfillment, findsOneWidget);
          expect(
            Directionality.of(tester.element(fulfillment)),
            language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          );
          final selectorRect = tester.getRect(fulfillment);
          expect(selectorRect.left, greaterThanOrEqualTo(0));
          expect(selectorRect.right, lessThanOrEqualTo(size.width));
          await tester.tap(find.text(language == 'en' ? 'Delivery' : 'توصيل'));
          await tester.pumpAndSettle();
          expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
          expect(find.byType(TextFormField), findsNWidgets(2));
          expect(tester.takeException(), isNull);
        }
      }
    });
  });

  group('responsive order details', () {
    testWidgets('orders list remains readable in Arabic and English', (
      tester,
    ) async {
      const sizes = [Size(390, 844), Size(800, 1024), Size(1280, 900)];
      for (final language in ['en', 'ar']) {
        for (final size in sizes) {
          await signInAs('patient');
          FakeServer().on(
            'GET',
            '/orders',
            json: [
              {
                'id': 7,
                'status': 'pending',
                'fulfillment': 'pickup',
                'total': 30,
                'createdAt': '2026-10-30T10:00:00.000Z',
                'pharmacyName': 'Hope Pharmacy',
                'itemCount': 2,
              },
            ],
          );
          await pumpScreen(
            tester,
            const OrdersScreen(),
            size: size,
            language: language,
          );

          final pharmacy = find.text('Hope Pharmacy');
          expect(pharmacy, findsOneWidget);
          expect(
            Directionality.of(tester.element(pharmacy)),
            language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          );
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets('order information stacks on phones in Arabic and English', (
      tester,
    ) async {
      const sizes = [Size(390, 844), Size(800, 1024), Size(1280, 900)];
      for (final language in ['en', 'ar']) {
        for (final size in sizes) {
          await signInAs('patient');
          FakeServer().on(
            'GET',
            '/orders/7',
            json: {...orderJson(), 'pharmacyName': 'Hope Pharmacy'},
          );
          await pumpScreen(
            tester,
            const OrderDetailScreen(orderId: 7),
            size: size,
            language: language,
          );

          final pharmacyName = find.text('Hope Pharmacy');
          expect(pharmacyName, findsOneWidget);
          expect(
            Directionality.of(tester.element(pharmacyName)),
            language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          );
          if (language == 'en') {
            final pharmacyLabel = tester.getRect(find.text('Pharmacy'));
            final pharmacyValue = tester.getRect(pharmacyName);
            if (size.width <= 520) {
              expect(pharmacyValue.top, greaterThan(pharmacyLabel.bottom));
            } else {
              expect(pharmacyValue.top, lessThan(pharmacyLabel.bottom));
            }
          }
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets(
      'completed order is presented as terminal, not active progress',
      (tester) async {
        await signInAs('patient');
        FakeServer().on(
          'GET',
          '/orders/7',
          json: orderJson(status: 'completed'),
        );
        await pumpScreen(
          tester,
          const OrderDetailScreen(orderId: 7),
          language: 'en',
        );

        expect(find.text('Order completed.'), findsOneWidget);
        expect(find.byIcon(Icons.radio_button_checked_rounded), findsNothing);
        expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsNothing);
      },
    );
  });
}
