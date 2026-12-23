// The administrator, pharmacy and patient pages that share data through the server.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/screens/patient/health_products_screen.dart';
import 'package:shifa_app/screens/patient/notifications_screen.dart';
import 'package:shifa_app/screens/patient/pharmacy_application_screen.dart';
import 'package:shifa_app/screens/patient/support_screen.dart';
import 'package:shifa_app/screens/pharmacy_admin/pharmacy_services_tab.dart';
import 'package:shifa_app/screens/platform_admin/settings_page.dart';
import 'package:shifa_app/screens/platform_admin/support_pages.dart';
import 'package:shifa_app/screens/platform_admin/users_page.dart';
import 'package:shifa_app/screens/platform_admin/videos_page.dart';

import 'support/test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  Size size = const Size(1100, 2400),
}) => pumpScreen(
  tester,
  Scaffold(body: SingleChildScrollView(child: page)),
  size: size,
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _fill(WidgetTester tester, String label, String text) =>
    tester.enterText(find.widgetWithText(TextFormField, label), text);

void main() {
  testWidgets('approving a pharmacy application asks first', (tester) async {
    await signInAs('platform_admin');
    final server = FakeServer()
      ..on(
        'GET',
        '/platform-admin/applications',
        json: [
          {
            'id': 4,
            'pharmacyName': 'صيدلية النور',
            'area': 'نابلس',
            'address': 'شارع رفيديا',
            'phone': '0599000000',
            'licenseNumber': 'LIC-77',
            'status': 'pending',
            'applicantName': 'ليلى',
            'applicantEmail': 'layla@example.test',
          },
        ],
      )
      ..on('PATCH', '/platform-admin/applications/4', json: {'id': 4});
    await _pump(tester, const AdminVerificationPage());
    expect(find.text('LIC-77'), findsOneWidget);

    await _tap(tester, find.widgetWithText(FilledButton, 'قبول'));
    expect(server.calls('PATCH', '/platform-admin/applications/4'), isEmpty);
    await _tap(tester, find.widgetWithText(FilledButton, 'تأكيد القبول'));
    final sent = server.calls('PATCH', '/platform-admin/applications/4').single;
    expect(server.jsonOf(sent)['decision'], 'approved');
  });

  testWidgets('a reply to a complaint is saved with its status', (
    tester,
  ) async {
    await signInAs('platform_admin');
    final server = FakeServer()
      ..on(
        'GET',
        '/platform-admin/complaints',
        json: [
          {
            'id': 3,
            'subject': 'تأخير',
            'body': 'تأخر الطلب',
            'status': 'open',
            'priority': 'normal',
            'fromName': 'سارة',
            'fromEmail': 'sara@example.test',
          },
        ],
      )
      ..on('PATCH', '/platform-admin/complaints/3', json: {'id': 3});
    await _pump(tester, const AdminComplaintsPage());
    await _tap(tester, find.widgetWithText(OutlinedButton, 'معالجة'));
    await _fill(tester, 'ردّك (يظهر للمريض)', 'نعتذر');
    await _tap(tester, find.widgetWithText(FilledButton, 'حفظ'));

    final sent = server.calls('PATCH', '/platform-admin/complaints/3').single;
    expect(server.jsonOf(sent), {
      'status': 'in_progress',
      'priority': 'normal',
      'reply': 'نعتذر',
    });
  });

  testWidgets('a platform rule is saved when switched', (tester) async {
    await signInAs('platform_admin');
    final server = FakeServer()
      ..on('GET', '/platform', json: {'maintenanceMode': false})
      ..on('PUT', '/platform-admin/settings', json: {'maintenanceMode': true});
    await _pump(tester, const AdminSettingsPage());
    final rule = find.widgetWithText(SwitchListTile, 'وضع الصيانة');
    await _tap(tester, rule);

    final sent = server.calls('PUT', '/platform-admin/settings').single;
    expect(server.jsonOf(sent), {'maintenanceMode': true});
    expect(tester.widget<SwitchListTile>(rule).value, isTrue);
  });

  testWidgets('suspending a user asks first', (tester) async {
    await signInAs('platform_admin');
    final server = FakeServer()
      ..on(
        'GET',
        '/platform-admin/users',
        json: [
          {
            'id': 2,
            'name': 'سارة',
            'email': 'sara@example.test',
            'role': 'patient',
          },
        ],
      )
      ..on('PATCH', '/platform-admin/users/2/suspension', json: {'id': 2});
    await _pump(tester, const AdminUsersPage());
    await _tap(tester, find.byTooltip('إجراءات'));
    await _tap(tester, find.text('إيقاف الحساب'));
    await _tap(tester, find.widgetWithText(FilledButton, 'إيقاف'));

    final sent = server
        .calls('PATCH', '/platform-admin/users/2/suspension')
        .single;
    expect(server.jsonOf(sent), {'suspended': true});
  });

  testWidgets('password reset requests are listed and answered', (tester) async {
    await signInAs('platform_admin');
    final server = FakeServer()
      ..on('GET', '/platform-admin/users', json: [
        {'id': 2, 'name': 'سارة', 'email': 'sara@example.test', 'role': 'patient'},
      ])
      ..on('GET', '/platform-admin/password-reset-requests', json: [
        {
          'id': 7, 'userId': 2, 'name': 'سارة', 'email': 'sara@example.test', 'role': 'patient',
          'phone': null, 'contact': '0599111222', 'createdAt': '2026-12-23T08:00:00.000Z',
        },
        {
          'id': 8, 'userId': 3, 'name': 'أحمد', 'email': 'ahmad@example.test', 'role': 'patient',
          'phone': '0598', 'contact': null, 'createdAt': '2026-12-23T09:00:00.000Z',
        },
      ])
      ..on('POST', '/platform-admin/users/2/reset-password', json: {'temporaryPassword': 'Tmp-123'})
      ..on('POST', '/platform-admin/password-reset-requests/8/dismiss', status: 204);
    await _pump(tester, const AdminUsersPage());
    expect(find.text('طلبات استعادة كلمة المرور (2)'), findsOneWidget);
    expect(find.textContaining('0599111222'), findsOneWidget);

    await _tap(tester, find.text('إغلاق').last);
    expect(server.calls('POST', '/platform-admin/password-reset-requests/8/dismiss'), hasLength(1));

    await _tap(tester, find.text('كلمة مؤقتة').first);
    await _tap(tester, find.widgetWithText(FilledButton, 'إعادة تعيين'));
    expect(server.calls('POST', '/platform-admin/users/2/reset-password'), hasLength(1));
    expect(find.text('Tmp-123'), findsOneWidget);
  });

  testWidgets('a video needs a web link', (tester) async {
    await signInAs('platform_admin');
    final server = FakeServer()
      ..on('GET', '/videos', json: [])
      ..on('POST', '/platform-admin/videos', status: 201, json: {'id': 1});
    await _pump(tester, const AdminVideosPage());
    await _tap(tester, find.text('فيديو جديد'));
    await _fill(tester, 'العنوان بالعربية', 'البخاخ');
    await _fill(tester, 'العنوان بالإنجليزية', 'Inhaler');
    await _fill(tester, 'رابط الفيديو', 'javascript:alert(1)');
    await _tap(tester, find.widgetWithText(FilledButton, 'إضافة'));
    expect(server.calls('POST', '/platform-admin/videos'), isEmpty);

    await _fill(tester, 'رابط الفيديو', 'https://example.org/v');
    await _tap(tester, find.widgetWithText(FilledButton, 'إضافة'));
    expect(server.calls('POST', '/platform-admin/videos'), hasLength(1));
  });

  testWidgets('the pharmacy publishes a service and a product', (tester) async {
    await signInAs('pharmacy_admin');
    final server = FakeServer()
      ..on(
        'GET',
        '/pharmacy-admin/services',
        json: {
          'services': ['vaccines'],
        },
      )
      ..on('GET', '/pharmacy-admin/products', json: [])
      ..on('PUT', '/pharmacy-admin/services', json: {'services': []})
      ..on('POST', '/pharmacy-admin/products', status: 201, json: {'id': 1});
    await _pump(
      tester,
      const PharmacyServicesTab(),
      size: const Size(390, 1600),
    );

    await _tap(tester, find.widgetWithText(FilterChip, 'فحص السكر'));
    final services = server.calls('PUT', '/pharmacy-admin/services').single;
    expect(server.jsonOf(services)['services'], ['vaccines', 'blood_sugar']);

    await _tap(tester, find.text('منتج جديد'));
    await _fill(tester, 'اسم المنتج', 'واقي شمس');
    await _fill(tester, 'السعر (₪)', '0');
    await _tap(tester, find.widgetWithText(FilledButton, 'إضافة'));
    expect(server.calls('POST', '/pharmacy-admin/products'), isEmpty);
    await _fill(tester, 'السعر (₪)', '35');
    await _tap(tester, find.widgetWithText(FilledButton, 'إضافة'));
    final product = server.calls('POST', '/pharmacy-admin/products').single;
    expect(server.jsonOf(product)['price'], 35);
  });

  testWidgets('patients see products with their pharmacy and can filter', (
    tester,
  ) async {
    final server = FakeServer()
      ..on(
        'GET',
        '/products',
        json: [
          {
            'id': 1,
            'name': 'شامبو',
            'category': 'hair',
            'price': 22.5,
            'pharmacyId': 9,
            'pharmacyName': 'صيدلية الأمل',
            'area': 'نابلس',
          },
        ],
      );
    await pumpScreen(tester, const HealthProductsScreen());
    expect(find.text('شامبو'), findsOneWidget);
    expect(find.textContaining('صيدلية الأمل'), findsOneWidget);
    expect(find.textContaining('22.50'), findsOneWidget);

    await _tap(tester, find.widgetWithText(ChoiceChip, 'عناية بالشعر'));
    expect(server.requests.last.url.queryParameters['category'], 'hair');
  });

  testWidgets('a patient sends a complaint and reads the reply', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on(
        'GET',
        '/complaints',
        json: [
          {
            'id': 1,
            'subject': 'قديمة',
            'body': 'نص',
            'status': 'closed',
            'reply': 'تم الحل',
          },
        ],
      )
      ..on('POST', '/complaints', status: 201, json: {'id': 2});
    await pumpScreen(tester, const SupportScreen());
    expect(find.textContaining('تم الحل'), findsOneWidget);

    await _tap(tester, find.text('شكوى جديدة'));
    await _fill(tester, 'الموضوع', 'مشكلة');
    await _fill(tester, 'ماذا حدث؟', 'التفاصيل');
    await _tap(tester, find.widgetWithText(FilledButton, 'إرسال'));
    final sent = server.calls('POST', '/complaints').single;
    expect(server.jsonOf(sent), {'subject': 'مشكلة', 'body': 'التفاصيل'});
  });

  testWidgets('a pharmacy owner applies from their account', (tester) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on('GET', '/pharmacy-applications', json: [])
      ..on('POST', '/pharmacy-applications', status: 201, json: {'id': 1});
    await pumpScreen(tester, const PharmacyApplicationScreen());
    await _tap(tester, find.text('قدّم طلبًا'));
    await _fill(tester, 'اسم الصيدلية', 'النور');
    await _fill(tester, 'المدينة أو المنطقة', 'نابلس');
    await _fill(tester, 'العنوان', 'رفيديا');
    await _fill(tester, 'هاتف الصيدلية', '0599000000');
    await _fill(tester, 'رقم رخصة الصيدلية', 'LIC-1');
    await _tap(tester, find.widgetWithText(FilledButton, 'إرسال الطلب'));
    final sent = server.calls('POST', '/pharmacy-applications').single;
    expect(server.jsonOf(sent)['licenseNumber'], 'LIC-1');
  });

  testWidgets('announcements show in the patient notifications', (
    tester,
  ) async {
    await signInAs('patient');
    FakeServer()
      ..on(
        'GET',
        '/announcements',
        json: [
          {'id': 1, 'title': 'صيانة الليلة', 'body': 'من 12 إلى 1'},
        ],
      )
      ..on('GET', '/alerts', json: []);
    await pumpScreen(tester, const NotificationsScreen());
    expect(find.text('صيانة الليلة'), findsOneWidget);
  });
}
