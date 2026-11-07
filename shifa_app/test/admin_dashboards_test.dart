import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/screens/pharmacy_admin/dashboard_screen.dart';
import 'package:shifa_app/screens/platform_admin/overview_screen.dart';

import 'support/test_support.dart';

Map<String, dynamic> _summary({bool platform = false}) => {
  'range': {'from': '2026-10-01', 'to': '2026-10-30'},
  'orders': {
    'total': 7,
    'byStatus': {
      'completed': 2,
      'cancelled': 1,
      'rejected': 1,
      'pending': 2,
      'awaiting_prescription': 1,
    },
  },
  'revenue': 65.0,
  'itemsRevenue': 60.0,
  'deliveryFees': 5.0,
  'averageOrderValue': 32.5,
  'cancellationRate': 0.286,
  'completedByFulfillment': {
    'pickup': {'orders': 1, 'revenue': 50.0},
    'delivery': {'orders': 1, 'revenue': 15.0},
  },
  'ratings': {'count': 2, 'average': 4.0},
  'prescriptionsReviewed': {'approved': 1, 'rejected': 1},
  if (platform)
    'platform': {
      'users': {
        'total': 5,
        'new': 2,
        'byRole': {'patient': 3, 'pharmacy_admin': 1, 'platform_admin': 1},
      },
      'pharmacies': {'total': 3, 'withCompletedOrders': 2},
      'medicinesInCatalog': 3,
      'donations': {
        'submitted': 2,
        'byStatus': {
          'pending_review': 1,
          'under_review': 0,
          'preliminarily_accepted': 1,
          'rejected': 0,
        },
      },
    },
};

Map<String, dynamic> _donation({String status = 'pending_review'}) => {
  'id': 4,
  'donorName': 'سارة',
  'medicineName': 'باراسيتامول',
  'strength': '500 ملغ',
  'form': 'أقراص',
  'quantity': '2 علب',
  'expiryDate': '2027-05-01',
  'storageConditions': 'مكان جاف',
  'notes': null,
  'approximateArea': 'رام الله',
  'hasPhoto': false,
  'status': status,
  'reviewNote': null,
  'createdAt': '2026-10-30T10:00:00.000Z',
};

/// Everything the pharmacy dashboard asks for when it opens.
FakeServer _pharmacyServer() => FakeServer()
  ..on('GET', '/pharmacy-admin/pharmacy', json: pharmacyJson())
  ..on(
    'GET',
    '/pharmacy-admin/alerts',
    json: {
      'summary': {'pendingOrders': 2, 'prescriptionsToReview': 1},
      'alerts': [
        {
          'medicineId': 1,
          'name': 'باراسيتامول',
          'type': 'low_stock',
          'severity': 'warning',
          'quantity': 3,
          'lowStockThreshold': 5,
          'expiryDate': null,
        },
        {
          'medicineId': 2,
          'name': 'أموكسيسيلين',
          'type': 'expired',
          'severity': 'urgent',
          'quantity': 10,
          'lowStockThreshold': 5,
          'expiryDate': '2026-10-27',
          'daysLeft': -3,
        },
      ],
    },
  )
  ..on('GET', '/pharmacy-admin/reports/summary', json: _summary())
  ..on(
    'GET',
    '/pharmacy-admin/reports/sales-by-day',
    json: [
      {'date': '2026-10-29', 'orders': 1, 'completed': 1, 'revenue': 20.0},
      {'date': '2026-10-30', 'orders': 3, 'completed': 1, 'revenue': 45.0},
    ],
  )
  ..on(
    'GET',
    '/pharmacy-admin/reports/top-medicines',
    json: [
      {
        'medicineId': 1,
        'name': 'باراسيتامول',
        'strength': '500 ملغ',
        'units': 4,
        'revenue': 40.0,
        'orders': 2,
      },
    ],
  );

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(Tab, label));
  await tester.pumpAndSettle();
}

void main() {
  group('pharmacy dashboard', () {
    testWidgets('only a pharmacy manager can open it', (tester) async {
      await signInAs('patient');
      FakeServer();
      await pumpScreen(tester, const PharmacistDashboardScreen());
      expect(
        find.text('هذه الصفحة غير متاحة لنوع حسابك الحالي.'),
        findsOneWidget,
      );
    });

    testWidgets('a signed-out visitor is asked to sign in', (tester) async {
      signedOut();
      FakeServer();
      await pumpScreen(tester, const PharmacistDashboardScreen());
      expect(find.text('سجّل الدخول للمتابعة'), findsOneWidget);
    });

    testWidgets(
      'the overview shows what needs attention and the stock alerts',
      (tester) async {
        await signInAs('pharmacy_admin');
        _pharmacyServer();
        await pumpScreen(tester, const PharmacistDashboardScreen());

        expect(find.text('صيدلية الأمل'), findsOneWidget);
        expect(find.text('طلبات بانتظار قرارك'), findsOneWidget);
        expect(find.text('2'), findsWidgets);
        expect(find.text('وصفات للمراجعة'), findsOneWidget);
        expect(find.text('65.00 ₪'), findsOneWidget);
        expect(find.text('باراسيتامول قليل: بقي 3.'), findsOneWidget);
        expect(
          find.text('أموكسيسيلين منتهي الصلاحية منذ 3 يوم.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('orders: lists pending orders, then confirms one', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      final server = _pharmacyServer()
        ..on(
          'GET',
          '/pharmacy-admin/orders',
          json: [
            {
              'id': 7,
              'status': 'pending',
              'fulfillment': 'pickup',
              'total': 30.0,
              'createdAt': '2026-10-30T10:00:00.000Z',
              'customerName': 'سارة',
              'itemCount': 2,
              'pendingPrescriptions': 0,
            },
          ],
        )
        ..on(
          'GET',
          '/pharmacy-admin/orders/7',
          json: orderJson(
            status: 'pending',
            nextStatuses: ['confirmed', 'rejected'],
          ),
        )
        ..on(
          'PATCH',
          '/pharmacy-admin/orders/7/status',
          json: orderJson(
            status: 'confirmed',
            nextStatuses: ['preparing', 'rejected'],
          ),
        );
      await pumpScreen(tester, const PharmacistDashboardScreen());
      await _openTab(tester, 'الطلبات');

      expect(
        server
            .calls('GET', '/pharmacy-admin/orders')
            .single
            .url
            .queryParameters,
        {'status': 'pending'},
      );
      expect(find.textContaining('طلب رقم 7 · سارة'), findsOneWidget);
      await tester.tap(find.textContaining('طلب رقم 7 · سارة'));
      await tester.pumpAndSettle();

      // The order page offers exactly the steps the server allows.
      expect(find.text('تأكيد الطلب'), findsOneWidget);
      expect(find.text('رفض الطلب'), findsOneWidget);
      expect(find.text('بدء التجهيز'), findsNothing);

      await tester.tap(find.text('تأكيد الطلب'));
      await tester.pumpAndSettle();
      expect(
        server.jsonOf(
          server.calls('PATCH', '/pharmacy-admin/orders/7/status').single,
        ),
        {'status': 'confirmed'},
      );
    });

    testWidgets('orders: rejecting needs a confirmation', (tester) async {
      await signInAs('pharmacy_admin');
      final server = _pharmacyServer()
        ..on(
          'GET',
          '/pharmacy-admin/orders',
          json: [
            {
              'id': 7,
              'status': 'pending',
              'fulfillment': 'pickup',
              'total': 30.0,
              'createdAt': '2026-10-30T10:00:00.000Z',
              'customerName': 'سارة',
              'itemCount': 1,
              'pendingPrescriptions': 0,
            },
          ],
        )
        ..on(
          'GET',
          '/pharmacy-admin/orders/7',
          json: orderJson(
            status: 'pending',
            nextStatuses: ['confirmed', 'rejected'],
          ),
        )
        ..on(
          'PATCH',
          '/pharmacy-admin/orders/7/status',
          json: orderJson(status: 'rejected'),
        );
      await pumpScreen(tester, const PharmacistDashboardScreen());
      await _openTab(tester, 'الطلبات');
      await tester.tap(find.textContaining('طلب رقم 7'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(OutlinedButton, 'رفض الطلب'));
      await tester.pumpAndSettle();
      expect(server.calls('PATCH', '/pharmacy-admin/orders/7/status'), isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'رفض الطلب'));
      await tester.pumpAndSettle();
      expect(
        server.jsonOf(
          server.calls('PATCH', '/pharmacy-admin/orders/7/status').single,
        ),
        {'status': 'rejected'},
      );
    });

    testWidgets(
      'orders: approves a prescription, and rejecting one needs a reason',
      (tester) async {
        await signInAs('pharmacy_admin');
        final server = _pharmacyServer()
          ..on(
            'GET',
            '/pharmacy-admin/orders',
            json: [
              {
                'id': 7,
                'status': 'awaiting_prescription',
                'fulfillment': 'pickup',
                'total': 30.0,
                'createdAt': '2026-10-30T10:00:00.000Z',
                'customerName': 'سارة',
                'itemCount': 1,
                'pendingPrescriptions': 1,
              },
            ],
          )
          ..on(
            'GET',
            '/pharmacy-admin/orders/7',
            json: orderJson(
              status: 'awaiting_prescription',
              needsPrescription: true,
              prescriptions: [prescriptionJson()],
              nextStatuses: ['rejected'],
            ),
          )
          ..on(
            'POST',
            '/pharmacy-admin/orders/7/prescriptions/1/review',
            json: orderJson(status: 'pending'),
          );
        await pumpScreen(tester, const PharmacistDashboardScreen());
        await _openTab(tester, 'الطلبات');
        await tester.tap(find.widgetWithText(ChoiceChip, 'الكل'));
        await tester.pumpAndSettle();
        expect(find.text('وصفة بانتظار المراجعة'), findsOneWidget);
        await tester.tap(find.textContaining('طلب رقم 7'));
        await tester.pumpAndSettle();

        // A rejection must say why.
        await tester.tap(find.widgetWithText(OutlinedButton, 'رفض').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('رفض الوصفة'));
        await tester.pumpAndSettle();
        expect(find.text('هذا الحقل مطلوب.'), findsOneWidget);
        expect(
          server.calls(
            'POST',
            '/pharmacy-admin/orders/7/prescriptions/1/review',
          ),
          isEmpty,
        );
        await tester.enterText(find.byType(TextField).last, 'الصورة غير واضحة');
        await tester.tap(find.text('رفض الوصفة'));
        await tester.pumpAndSettle();
        expect(
          server.jsonOf(
            server
                .calls(
                  'POST',
                  '/pharmacy-admin/orders/7/prescriptions/1/review',
                )
                .single,
          ),
          {'decision': 'rejected', 'note': 'الصورة غير واضحة'},
        );

        await tester.tap(find.text('موافقة'));
        await tester.pumpAndSettle();
        expect(
          server.jsonOf(
            server
                .calls(
                  'POST',
                  '/pharmacy-admin/orders/7/prescriptions/1/review',
                )
                .last,
          ),
          {'decision': 'approved'},
        );
      },
    );

    testWidgets(
      'stock: lists medicines, switches availability and saves a new quantity',
      (tester) async {
        await signInAs('pharmacy_admin');
        final server = _pharmacyServer()
          ..on(
            'GET',
            '/pharmacy-admin/inventory',
            json: [
              {
                'medicineId': 1,
                'name': 'باراسيتامول',
                'genericName': 'Paracetamol',
                'strength': '500 ملغ',
                'price': 8.5,
                'available': true,
                'quantity': 3,
                'lowStockThreshold': 5,
                'expiryDate': '2027-01-01',
              },
              {
                'medicineId': 2,
                'name': 'فيتامين C',
                'genericName': 'Vitamin C',
                'strength': '1000 ملغ',
                'price': 14.0,
                'available': true,
                'quantity': null,
                'lowStockThreshold': 5,
                'expiryDate': null,
              },
            ],
          )
          ..on('PUT', '/pharmacy-admin/inventory/1', json: {})
          ..on('PUT', '/pharmacy-admin/inventory/2', json: {});
        await pumpScreen(tester, const PharmacistDashboardScreen());
        await _openTab(tester, 'المخزون');

        expect(find.text('باراسيتامول · 500 ملغ'), findsOneWidget);
        expect(find.text('8.50 ₪'), findsOneWidget);
        expect(find.text('الكمية: 3'), findsOneWidget);
        expect(find.text('الكمية: غير محسوبة'), findsOneWidget);
        expect(find.text('الانتهاء: 2027-01-01'), findsOneWidget);

        // The switch only changes availability; the other values stay as they are on the server.
        await tester.tap(find.byType(Switch).first);
        await tester.pumpAndSettle();
        expect(
          server.jsonOf(
            server.calls('PUT', '/pharmacy-admin/inventory/1').single,
          ),
          {'price': 8.5, 'available': false},
        );

        // Editing sends the quantity and the expiry date.
        await tester.tap(find.byTooltip('تعديل').first);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'الكمية (اختياري)'),
          '40',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'السعر (₪)'),
          '9',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
        await tester.pumpAndSettle();
        final sent = server.jsonOf(
          server.calls('PUT', '/pharmacy-admin/inventory/1').last,
        );
        expect(sent['price'], 9.0);
        expect(sent['quantity'], 40);
        expect(sent['expiryDate'], '2027-01-01');
        expect(sent['available'], true);
      },
    );

    testWidgets(
      'stock: clearing the quantity tells the server to stop counting',
      (tester) async {
        await signInAs('pharmacy_admin');
        final server = _pharmacyServer()
          ..on(
            'GET',
            '/pharmacy-admin/inventory',
            json: [
              {
                'medicineId': 1,
                'name': 'باراسيتامول',
                'genericName': 'Paracetamol',
                'strength': '500 ملغ',
                'price': 8.5,
                'available': true,
                'quantity': 3,
                'lowStockThreshold': 5,
                'expiryDate': null,
              },
            ],
          )
          ..on('PUT', '/pharmacy-admin/inventory/1', json: {});
        await pumpScreen(tester, const PharmacistDashboardScreen());
        await _openTab(tester, 'المخزون');
        await tester.tap(find.byTooltip('تعديل').first);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'الكمية (اختياري)'),
          '',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
        await tester.pumpAndSettle();
        final sent = server.jsonOf(
          server.calls('PUT', '/pharmacy-admin/inventory/1').single,
        );
        expect(sent.containsKey('quantity'), isTrue);
        expect(sent['quantity'], isNull);
      },
    );

    testWidgets('stock: removes a medicine after asking', (tester) async {
      await signInAs('pharmacy_admin');
      final server = _pharmacyServer()
        ..on(
          'GET',
          '/pharmacy-admin/inventory',
          json: [
            {
              'medicineId': 1,
              'name': 'باراسيتامول',
              'genericName': 'Paracetamol',
              'strength': '500 ملغ',
              'price': 8.5,
              'available': true,
              'quantity': null,
              'lowStockThreshold': 5,
              'expiryDate': null,
            },
          ],
        )
        ..on('DELETE', '/pharmacy-admin/inventory/1', status: 204);
      await pumpScreen(tester, const PharmacistDashboardScreen());
      await _openTab(tester, 'المخزون');
      await tester.tap(find.byTooltip('إزالة').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'إزالة'));
      await tester.pumpAndSettle();
      expect(server.calls('DELETE', '/pharmacy-admin/inventory/1').length, 1);
    });

    testWidgets('stock: adding a medicine needs a choice from the catalog', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      final server = _pharmacyServer()
        ..on('GET', '/pharmacy-admin/inventory', json: []);
      await pumpScreen(tester, const PharmacistDashboardScreen());
      await _openTab(tester, 'المخزون');
      expect(
        find.text('مخزون الصيدلية فارغ.'),
        findsOneWidget,
      );

      await tester.tap(find.text('إضافة دواء').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'السعر (₪)'),
        '12',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
      await tester.pumpAndSettle();
      expect(
        find.text('اختر دواءً من الكتالوج أو أضف دواءً جديدًا.'),
        findsOneWidget,
      );
      expect(server.requests.where((r) => r.method == 'PUT'), isEmpty);
    });

    testWidgets('profile: saves details, opening hours and delivery zones', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      final server = _pharmacyServer()
        ..on('PUT', '/pharmacy-admin/pharmacy', json: pharmacyJson())
        ..on('PUT', '/pharmacy-admin/hours', json: pharmacyJson())
        ..on('PUT', '/pharmacy-admin/delivery-zones', json: pharmacyJson());
      await pumpScreen(tester, const PharmacistDashboardScreen());
      await _openTab(tester, 'الصيدلية');

      await tester.enterText(
        find.widgetWithText(TextFormField, 'اسم الصيدلية'),
        'صيدلية الأمل الجديدة',
      );
      await tester.ensureVisible(find.text('حفظ المعلومات'));
      await tester.tap(find.text('حفظ المعلومات'));
      await tester.pumpAndSettle();
      final details = server.jsonOf(
        server.calls('PUT', '/pharmacy-admin/pharmacy').single,
      );
      expect(details['name'], 'صيدلية الأمل الجديدة');
      expect(details['latitude'], 31.9);
      expect(details['deliveryAvailable'], true);

      await tester.ensureVisible(find.text('حفظ ساعات العمل'));
      await tester.tap(find.text('حفظ ساعات العمل'));
      await tester.pumpAndSettle();
      final hours = server.requests.firstWhere(
        (r) => r.method == 'PUT' && r.url.path.endsWith('/hours'),
      );
      expect(hours.body, contains('"day":0'));
      expect(
        hours.body,
        contains('"closed":true'),
      ); // Friday is closed in the sample

      // A delivery zone with no name is refused.
      await tester.ensureVisible(find.text('إضافة منطقة'));
      await tester.tap(find.text('إضافة منطقة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حفظ المناطق'));
      await tester.pumpAndSettle();
      expect(find.textContaining('لكل منطقة اسم غير مكرر'), findsOneWidget);
      expect(server.calls('PUT', '/pharmacy-admin/delivery-zones'), isEmpty);
    });

    testWidgets(
      'reports: shows the key figures, the chart and the best sellers',
      (tester) async {
        await signInAs('pharmacy_admin');
        final server = _pharmacyServer();
        await pumpScreen(tester, const PharmacistDashboardScreen());
        await _openTab(tester, 'التقارير');

        expect(find.text('الإيراد (الطلبات المكتملة)'), findsOneWidget);
        expect(find.text('32.50 ₪'), findsOneWidget);
        expect(find.text('28.6%'), findsOneWidget);
        expect(find.textContaining('4.0 (2)'), findsOneWidget);
        expect(find.text('باراسيتامول · 500 ملغ'), findsOneWidget);
        expect(find.text('أعلى يوم: 45.00 ₪'), findsOneWidget);

        final first = server
            .calls('GET', '/pharmacy-admin/reports/summary')
            .last
            .url
            .queryParameters;
        await tester.tap(find.widgetWithText(ChoiceChip, 'آخر 7 يومًا'));
        await tester.pumpAndSettle();
        final week = server
            .calls('GET', '/pharmacy-admin/reports/summary')
            .last
            .url
            .queryParameters;
        expect(week['to'], first['to']);
        expect(week['from'] == first['from'], isFalse);
      },
    );

    testWidgets('donations: starts a review and rejecting needs a reason', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      final server = _pharmacyServer()
        ..on('GET', '/donation-review', json: [_donation()])
        ..on(
          'PATCH',
          '/donation-review/4',
          json: _donation(status: 'under_review'),
        );
      await pumpScreen(tester, const PharmacistDashboardScreen());
      await _openTab(tester, 'التبرعات');

      expect(
        server.calls('GET', '/donation-review').single.url.queryParameters,
        {'status': 'pending_review'},
      );
      expect(find.text('باراسيتامول'), findsOneWidget);
      await tester.tap(find.text('بدء المراجعة'));
      await tester.pumpAndSettle();
      expect(
        server.jsonOf(server.calls('PATCH', '/donation-review/4').single),
        {'status': 'under_review'},
      );

      await tester.tap(find.widgetWithText(OutlinedButton, 'رفض'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('رفض التبرع'));
      await tester.pumpAndSettle();
      expect(find.text('هذا الحقل مطلوب.'), findsOneWidget);
      expect(server.calls('PATCH', '/donation-review/4').length, 1);
    });
  });

  group('platform dashboard', () {
    FakeServer platformServer() => FakeServer()
      ..on(
        'GET',
        '/platform-admin/stats',
        json: {
          'users': 5,
          'pharmacies': 3,
          'medicines': 3,
          'availableOffers': 7,
          'orders': 12,
          'donationsToReview': 2,
          'ratings': 4,
        },
      )
      ..on(
        'GET',
        '/platform-admin/users',
        json: [
          {
            'id': 1,
            'name': 'Test User',
            'email': 'user@example.test',
            'role': 'platform_admin',
          },
          {
            'id': 2,
            'name': 'سارة',
            'email': 'sara@example.test',
            'role': 'patient',
          },
        ],
      )
      ..on(
        'GET',
        '/platform-admin/pharmacies',
        json: [
          {
            'id': 1,
            'name': 'صيدلية الأمل',
            'area': 'رام الله',
            'adminUserId': 3,
            'adminName': 'أحمد',
            'adminEmail': 'ahmad@example.test',
          },
          {
            'id': 2,
            'name': 'صيدلية الندى',
            'area': 'نابلس',
            'adminUserId': null,
            'adminName': null,
            'adminEmail': null,
          },
        ],
      );

    testWidgets('only a system administrator can open it', (tester) async {
      await signInAs('pharmacy_admin');
      FakeServer();
      await pumpScreen(tester, const PlatformAdminOverviewScreen());
      expect(
        find.text('هذه الصفحة غير متاحة لنوع حسابك الحالي.'),
        findsOneWidget,
      );
    });

    testWidgets('the overview shows the platform numbers', (tester) async {
      await signInAs('platform_admin');
      platformServer();
      await pumpScreen(tester, const PlatformAdminOverviewScreen());
      expect(find.text('نظرة عامة على المنصة'), findsOneWidget);
      expect(find.text('12'), findsOneWidget); // orders
      expect(find.text('7'), findsOneWidget); // available offers
      expect(find.text('تبرعات للمراجعة'), findsOneWidget);
    });

    testWidgets(
      'users: assigns pharmacy manager roles through pharmacy assignment only',
      (tester) async {
        await signInAs('platform_admin'); // this is the user with id 1
        final server = platformServer()
          ..on(
            'PATCH',
            '/platform-admin/users/2/role',
            json: {'id': 2, 'role': 'platform_admin'},
          );
        await pumpScreen(tester, const PlatformAdminOverviewScreen());
        await _openTab(tester, 'المستخدمون');

        expect(find.text('سارة'), findsOneWidget);
        final dropdowns = tester
            .widgetList<DropdownButton<String>>(
              find.byType(DropdownButton<String>),
            )
            .toList();
        expect(
          dropdowns.first.onChanged,
          isNull,
          reason: 'my own role is locked',
        );
        expect(dropdowns.last.onChanged, isNotNull);

        await tester.tap(find.byType(DropdownButton<String>).last);
        await tester.pumpAndSettle();
        expect(
          find.text('مدير صيدلية'),
          findsNothing,
          reason: 'patients must be assigned from the Pharmacies tab',
        );
        await tester.tap(find.text('مدير النظام').last);
        await tester.pumpAndSettle();
        expect(server.calls('PATCH', '/platform-admin/users/2/role'), isEmpty);
        await tester.tap(find.widgetWithText(FilledButton, 'تغيير'));
        await tester.pumpAndSettle();
        expect(
          server.jsonOf(
            server.calls('PATCH', '/platform-admin/users/2/role').single,
          ),
          {'role': 'platform_admin'},
        );
      },
    );

    testWidgets(
      'users: shows a clearable empty state when search has no matches',
      (tester) async {
        await signInAs('platform_admin');
        platformServer();
        await pumpScreen(
          tester,
          const PlatformAdminOverviewScreen(),
          language: 'en',
        );
        await _openTab(tester, 'Users');
        await tester.enterText(find.byType(TextField), 'missing-user');
        await tester.pumpAndSettle();

        expect(find.text('No matching users.'), findsOneWidget);
        await tester.tap(find.text('Clear search'));
        await tester.pumpAndSettle();
        expect(find.text('Test User'), findsOneWidget);
      },
    );

    testWidgets(
      'pharmacies: offers creation when the platform has no pharmacies',
      (tester) async {
        await signInAs('platform_admin');
        final server = platformServer()
          ..on('GET', '/platform-admin/pharmacies', json: [])
          ..on(
            'POST',
            '/platform-admin/pharmacies',
            status: 201,
            json: {'id': 3},
          );
        await pumpScreen(
          tester,
          const PlatformAdminOverviewScreen(),
          language: 'en',
        );
        await _openTab(tester, 'Pharmacies');

        expect(find.text('No pharmacies have been added yet.'), findsOneWidget);
        await tester.tap(find.text('Create pharmacy').last);
        await tester.pumpAndSettle();
        expect(find.text('New pharmacy'), findsOneWidget);
        expect(server.calls('POST', '/platform-admin/pharmacies'), isEmpty);
      },
    );

    testWidgets('users: the search box filters the list', (tester) async {
      await signInAs('platform_admin');
      platformServer();
      await pumpScreen(tester, const PlatformAdminOverviewScreen());
      await _openTab(tester, 'المستخدمون');
      await tester.enterText(find.byType(TextField), 'sara');
      await tester.pump();
      expect(find.text('سارة'), findsOneWidget);
      expect(find.text('Test User'), findsNothing);
    });

    testWidgets('pharmacies: shows the manager of each and assigns one', (
      tester,
    ) async {
      await signInAs('platform_admin');
      final server = platformServer()
        ..on(
          'PUT',
          '/platform-admin/pharmacies/2/admin',
          json: {'pharmacyId': 2, 'adminUserId': 2},
        );
      await pumpScreen(tester, const PlatformAdminOverviewScreen());
      await _openTab(tester, 'الصيدليات');

      expect(find.text('المدير: أحمد (ahmad@example.test)'), findsOneWidget);
      expect(find.text('بلا مدير'), findsOneWidget);

      await tester.tap(find.text('تعيين مدير'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('سارة'));
      await tester.pumpAndSettle();
      expect(
        server.jsonOf(
          server.calls('PUT', '/platform-admin/pharmacies/2/admin').single,
        ),
        {'userId': 2},
      );
    });

    testWidgets('pharmacies: removal asks for confirmation and calls the API', (
      tester,
    ) async {
      await signInAs('platform_admin');
      final server = platformServer()
        ..on('DELETE', '/platform-admin/pharmacies/1/admin', status: 204);
      await pumpScreen(tester, const PlatformAdminOverviewScreen());
      await _openTab(tester, 'الصيدليات');

      await tester.tap(find.byTooltip('إزالة المدير'));
      await tester.pumpAndSettle();
      expect(
        find.text('ستصبح الصيدلية بلا مدير، وسيعود حساب المدير إلى مريض.'),
        findsOneWidget,
      );
      expect(
        server.calls('DELETE', '/platform-admin/pharmacies/1/admin'),
        isEmpty,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'إزالة'));
      await tester.pumpAndSettle();
      expect(
        server.calls('DELETE', '/platform-admin/pharmacies/1/admin').length,
        1,
      );
    });

    testWidgets('pharmacies: creates a new pharmacy', (tester) async {
      await signInAs('platform_admin');
      final server = platformServer()
        ..on(
          'POST',
          '/platform-admin/pharmacies',
          status: 201,
          json: {'id': 3},
        );
      await pumpScreen(tester, const PlatformAdminOverviewScreen());
      await _openTab(tester, 'الصيدليات');
      await tester.tap(find.text('صيدلية جديدة'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('إنشاء'));
      await tester.pumpAndSettle();
      expect(
        find.text('أدخل الاسم والمنطقة واختر مديرًا من حسابات المرضى.'),
        findsOneWidget,
      );
      expect(server.calls('POST', '/platform-admin/pharmacies'), isEmpty);

      await tester.enterText(
        find.widgetWithText(TextField, 'اسم الصيدلية'),
        'صيدلية جديدة',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'المنطقة'),
        'الخليل',
      );
      await tester.tap(find.text('اختيار مدير من حسابات المرضى'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('سارة').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('إنشاء'));
      await tester.pumpAndSettle();
      expect(
        server.jsonOf(
          server.calls('POST', '/platform-admin/pharmacies').single,
        ),
        {'name': 'صيدلية جديدة', 'area': 'الخليل', 'adminUserId': 2},
      );
    });

    testWidgets('reviews: removes an abusive review', (tester) async {
      await signInAs('platform_admin');
      final server = platformServer()
        ..on(
          'GET',
          '/pharmacies/1/ratings',
          json: {
            'average': 1.0,
            'count': 1,
            'breakdown': {'1': 1, '2': 0, '3': 0, '4': 0, '5': 0},
            'ratings': [
              {
                'id': 8,
                'stars': 1,
                'comment': 'تعليق مسيء',
                'createdAt': '2026-10-30T10:00:00.000Z',
                'reviewer': 'مجهول',
              },
            ],
          },
        )
        ..on('DELETE', '/platform-admin/ratings/8', status: 204);
      await pumpScreen(tester, const PlatformAdminOverviewScreen());
      await _openTab(tester, 'التقييمات');

      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('صيدلية الأمل · رام الله').last);
      await tester.pumpAndSettle();
      expect(find.text('تعليق مسيء'), findsOneWidget);

      await tester.tap(find.byTooltip('حذف'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'حذف'));
      await tester.pumpAndSettle();
      expect(server.calls('DELETE', '/platform-admin/ratings/8').length, 1);
    });

    testWidgets('reports: adds the platform numbers and the pharmacy ranking', (
      tester,
    ) async {
      await signInAs('platform_admin');
      platformServer()
        ..on(
          'GET',
          '/platform-admin/reports/summary',
          json: _summary(platform: true),
        )
        ..on('GET', '/platform-admin/reports/sales-by-day', json: [])
        ..on('GET', '/platform-admin/reports/top-medicines', json: [])
        ..on(
          'GET',
          '/platform-admin/reports/top-pharmacies',
          json: [
            {
              'pharmacyId': 1,
              'name': 'صيدلية الأمل',
              'area': 'رام الله',
              'completedOrders': 2,
              'revenue': 65.0,
              'averageRating': 4.0,
              'ratingCount': 2,
            },
            {
              'pharmacyId': 2,
              'name': 'صيدلية الندى',
              'area': 'نابلس',
              'completedOrders': 0,
              'revenue': 0.0,
              'averageRating': null,
              'ratingCount': 0,
            },
          ],
        );
      await pumpScreen(tester, const PlatformAdminOverviewScreen());
      await _openTab(tester, 'التقارير');

      expect(find.text('المنصة'), findsOneWidget);
      expect(find.text('ترتيب الصيدليات'), findsOneWidget);
      expect(find.textContaining('صيدلية الأمل (رام الله)'), findsOneWidget);
      expect(find.text('لا يوجد إيراد في هذه الفترة.'), findsOneWidget);
    });

    testWidgets('speaks English', (tester) async {
      await signInAs('platform_admin');
      platformServer();
      await pumpScreen(
        tester,
        const PlatformAdminOverviewScreen(),
        language: 'en',
      );
      expect(find.text('Platform overview'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Users'), findsOneWidget);
    });
  });
}
