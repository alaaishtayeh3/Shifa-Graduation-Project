import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/screens/patient/account_screen.dart';
import 'package:shifa_app/screens/patient/addresses_screen.dart';

import 'support/test_support.dart';

Map<String, dynamic> _addressJson({
  int id = 5,
  String city = 'Ramallah',
  bool isDefault = true,
}) => {
  'id': id,
  'label': 'home',
  'city': city,
  'area': 'Al-Bireh',
  'neighborhood': 'Central',
  'street': 'Main Street',
  'buildingDetails': 'Building 8, floor 2',
  'deliveryInstructions': 'Call on arrival',
  'latitude': null,
  'longitude': null,
  'isDefault': isDefault,
};

void main() {
  testWidgets(
    'shows Arabic address empty state, validation, and saved result',
    (tester) async {
      await signInAs('patient');
      final addresses = <Map<String, dynamic>>[];
      late FakeServer server;
      server = FakeServer()
        ..on('GET', '/profile/addresses', builder: (_) => addresses)
        ..on(
          'POST',
          '/profile/addresses',
          builder: (request) {
            final body = server.jsonOf(request);
            final created = {
              ..._addressJson(id: 9, city: body['city'] as String),
              ...body,
            };
            addresses.add(created);
            return created;
          },
        );

      await pumpScreen(tester, const AddressesScreen(), language: 'ar');
      expect(find.text('عناوين التوصيل'), findsOneWidget);
      expect(find.text('لا توجد عناوين محفوظة بعد.'), findsOneWidget);
      expect(find.text('أضف عنوانك للبدء.'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('add-address')));
      await tester.pumpAndSettle();
      expect(find.text('إضافة عنوان'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('save-address')));
      await tester.pumpAndSettle();
      expect(find.text('هذا الحقل مطلوب.'), findsNWidgets(4));
      expect(server.calls('POST', '/profile/addresses'), isEmpty);

      await tester.enterText(
        find.byKey(const ValueKey('address-city')),
        'نابلس',
      );
      await tester.enterText(
        find.byKey(const ValueKey('address-area')),
        'البلدة القديمة',
      );
      await tester.enterText(
        find.byKey(const ValueKey('address-neighborhood')),
        'الحي الشرقي',
      );
      await tester.enterText(
        find.byKey(const ValueKey('address-street')),
        'شارع السوق',
      );
      await tester.tap(find.byKey(const ValueKey('save-address')));
      await tester.pumpAndSettle();

      expect(find.text('تمت إضافة العنوان بنجاح.'), findsOneWidget);
      expect(
        find.text('شارع السوق، الحي الشرقي، البلدة القديمة، نابلس'),
        findsOneWidget,
      );
    },
  );

  testWidgets('shows Arabic retry label and server failure state', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on(
        'GET',
        '/profile/addresses',
        status: 503,
        json: {'error': 'temporarily unavailable'},
      );

    await pumpScreen(tester, const AddressesScreen(), language: 'ar');
    expect(
      find.textContaining('الخدمة الخارجية غير متاحة حاليًا.'),
      findsOneWidget,
    );
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();
    expect(server.calls('GET', '/profile/addresses'), hasLength(2));
  });

  testWidgets('account opens the authenticated address manager', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()..on('GET', '/profile/addresses', json: []);

    await pumpScreen(tester, const PatientAccountScreen(), language: 'en');
    final link = find.text('Delivery addresses');
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();

    expect(find.byType(AddressesScreen), findsOneWidget);
    expect(find.text('No saved addresses yet.'), findsOneWidget);
    final request = server.calls('GET', '/profile/addresses').single;
    expect(request.headers['authorization'], 'Bearer test-token');
  });

  testWidgets('loads and displays address data and default label', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on('GET', '/profile/addresses', json: [_addressJson()]);

    await pumpScreen(tester, const AddressesScreen(), language: 'en');

    expect(find.text('Home'), findsOneWidget);
    expect(
      find.text('Main Street، Central، Al-Bireh، Ramallah'),
      findsOneWidget,
    );
    expect(find.text('Building 8, floor 2'), findsOneWidget);
    expect(find.text('Default'), findsOneWidget);
    expect(server.calls('GET', '/profile/addresses'), hasLength(1));
    expect(
      server.requests.single.headers['authorization'],
      'Bearer test-token',
    );
  });

  testWidgets('adds an address then reloads the list without sending userId', (
    tester,
  ) async {
    await signInAs('patient');
    final addresses = <Map<String, dynamic>>[];
    late FakeServer server;
    server = FakeServer()
      ..on('GET', '/profile/addresses', builder: (_) => addresses)
      ..on(
        'POST',
        '/profile/addresses',
        builder: (request) {
          final body = server.jsonOf(request);
          final created = {
            ..._addressJson(id: 9, city: body['city'] as String),
            ...body,
          };
          addresses.add(created);
          return created;
        },
      );

    await pumpScreen(tester, const AddressesScreen(), language: 'en');
    await tester.tap(find.byKey(const ValueKey('add-address')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('address-city')),
      'Nablus',
    );
    await tester.enterText(
      find.byKey(const ValueKey('address-area')),
      'Old City',
    );
    await tester.enterText(
      find.byKey(const ValueKey('address-neighborhood')),
      'East',
    );
    await tester.enterText(
      find.byKey(const ValueKey('address-street')),
      'Market Road',
    );
    await tester.tap(find.byKey(const ValueKey('save-address')));
    await tester.pumpAndSettle();

    final create = server.calls('POST', '/profile/addresses').single;
    expect(create.headers['authorization'], 'Bearer test-token');
    expect(server.jsonOf(create), {
      'label': 'home',
      'city': 'Nablus',
      'area': 'Old City',
      'neighborhood': 'East',
      'street': 'Market Road',
      'buildingDetails': null,
      'deliveryInstructions': null,
      'isDefault': false,
    });
    expect(server.jsonOf(create).containsKey('userId'), isFalse);
    expect(server.calls('GET', '/profile/addresses'), hasLength(2));
    expect(find.text('Market Road، East، Old City، Nablus'), findsOneWidget);
    expect(find.text('Address added.'), findsOneWidget);
  });

  testWidgets('edits an address and reloads updated values', (tester) async {
    await signInAs('patient');
    final addresses = <Map<String, dynamic>>[_addressJson()];
    late FakeServer server;
    server = FakeServer()
      ..on('GET', '/profile/addresses', builder: (_) => addresses)
      ..on(
        'PATCH',
        '/profile/addresses/5',
        builder: (request) {
          addresses[0] = {...addresses[0], ...server.jsonOf(request)};
          return addresses[0];
        },
      );

    await pumpScreen(tester, const AddressesScreen(), language: 'en');
    await tester.tap(find.byKey(const ValueKey('edit-address-5')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('address-city')),
      'Jerusalem',
    );
    await tester.tap(find.byKey(const ValueKey('save-address')));
    await tester.pumpAndSettle();

    final update = server.calls('PATCH', '/profile/addresses/5').single;
    expect(update.headers['authorization'], 'Bearer test-token');
    expect(server.jsonOf(update)['city'], 'Jerusalem');
    expect(server.jsonOf(update).containsKey('userId'), isFalse);
    expect(server.calls('GET', '/profile/addresses'), hasLength(2));
    expect(
      find.text('Main Street، Central، Al-Bireh، Jerusalem'),
      findsOneWidget,
    );
    expect(find.text('Address updated.'), findsOneWidget);
  });

  testWidgets('deletion requires confirmation and then refreshes the list', (
    tester,
  ) async {
    await signInAs('patient');
    final addresses = <Map<String, dynamic>>[_addressJson()];
    late FakeServer server;
    server = FakeServer()
      ..on('GET', '/profile/addresses', builder: (_) => addresses)
      ..on(
        'DELETE',
        '/profile/addresses/5',
        builder: (_) {
          addresses.clear();
          return null;
        },
      );

    await pumpScreen(tester, const AddressesScreen(), language: 'en');
    await tester.tap(find.byKey(const ValueKey('delete-address-5')));
    await tester.pumpAndSettle();
    expect(
      find.text('Are you sure you want to delete this address?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(server.calls('DELETE', '/profile/addresses/5'), isEmpty);

    await tester.tap(find.byKey(const ValueKey('delete-address-5')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-delete-address')));
    await tester.pumpAndSettle();

    final deletion = server.calls('DELETE', '/profile/addresses/5').single;
    expect(deletion.headers['authorization'], 'Bearer test-token');
    expect(deletion.body, isEmpty);
    expect(server.calls('GET', '/profile/addresses'), hasLength(2));
    expect(find.text('No saved addresses yet.'), findsOneWidget);
    expect(find.text('Address deleted.'), findsOneWidget);
  });

  testWidgets('shows a retry action when addresses fail to load', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on(
        'GET',
        '/profile/addresses',
        status: 503,
        json: {'error': 'temporarily unavailable'},
      );

    await pumpScreen(tester, const AddressesScreen(), language: 'en');
    expect(find.textContaining('temporarily unavailable'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(server.calls('GET', '/profile/addresses'), hasLength(2));
    expect(find.text('Retry'), findsOneWidget);
  });
}
