import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/screens/patient/account_screen.dart';
import 'package:shifa_app/screens/patient/notification_preferences_screen.dart';
import 'package:shifa_app/services/auth_session.dart';

import 'support/test_support.dart';

Map<String, dynamic> _preferences({
  bool orderUpdates = true,
  bool medicationReminders = true,
  bool medicineAvailability = false,
  bool promotions = false,
}) => {
  'order_updates': orderUpdates,
  'medication_reminders': medicationReminders,
  'medicine_availability': medicineAvailability,
  'promotions': promotions,
};

void main() {
  testWidgets('shows Arabic preference labels and saves a changed setting', (
    tester,
  ) async {
    await signInAs('patient');
    var preferences = _preferences();
    late FakeServer server;
    server = FakeServer()
      ..on(
        'GET',
        '/profile/notification-preferences',
        builder: (_) => preferences,
      )
      ..on(
        'PATCH',
        '/profile/notification-preferences',
        builder: (request) {
          preferences = {...preferences, ...server.jsonOf(request)};
          return preferences;
        },
      );

    await pumpScreen(
      tester,
      NotificationPreferencesScreen(session: AuthSession.instance),
      language: 'ar',
    );

    expect(find.text('تفضيلات الإشعارات'), findsOneWidget);
    expect(find.text('تحديثات الطلبات'), findsOneWidget);
    expect(find.text('تذكيرات الأدوية'), findsOneWidget);
    expect(find.text('توفر الأدوية'), findsOneWidget);
    expect(find.text('العروض والتخفيضات'), findsOneWidget);
    expect(
      find.text('اختر أنواع الإشعارات التي ترغب في تلقيها.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('notification-promotions')));
    await tester.pumpAndSettle();
    expect(
      server.jsonOf(
        server.calls('PATCH', '/profile/notification-preferences').single,
      ),
      {'promotions': true},
    );
  });

  testWidgets('shows Arabic retry state when preferences cannot load', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on(
        'GET',
        '/profile/notification-preferences',
        status: 503,
        json: {'error': 'temporarily unavailable'},
      );

    await pumpScreen(
      tester,
      NotificationPreferencesScreen(session: AuthSession.instance),
      language: 'ar',
    );
    expect(find.text('خطأ من الخادم (503).'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('retry-notification-preferences')),
    );
    await tester.pumpAndSettle();
    expect(
      server.calls('GET', '/profile/notification-preferences'),
      hasLength(2),
    );
  });

  testWidgets('account opens notification preferences for a signed-in user', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on('GET', '/profile/notification-preferences', json: _preferences());

    await pumpScreen(tester, const PatientAccountScreen(), language: 'en');
    final link = find.text('Notification preferences');
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();

    expect(find.byType(NotificationPreferencesScreen), findsOneWidget);
    expect(
      server.calls('GET', '/profile/notification-preferences'),
      hasLength(1),
    );
    expect(
      server.requests.single.headers['authorization'],
      'Bearer test-token',
    );
  });

  testWidgets('loads the four settings and their backend defaults', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on('GET', '/profile/notification-preferences', json: _preferences());

    await pumpScreen(
      tester,
      NotificationPreferencesScreen(session: AuthSession.instance),
      language: 'en',
    );

    expect(_switchValue(tester, 'order_updates'), isTrue);
    expect(_switchValue(tester, 'medication_reminders'), isTrue);
    expect(_switchValue(tester, 'medicine_availability'), isFalse);
    expect(_switchValue(tester, 'promotions'), isFalse);
    expect(
      server.requests.single.url.path,
      '/api/profile/notification-preferences',
    );
    expect(
      server.requests.single.headers['authorization'],
      'Bearer test-token',
    );
  });

  testWidgets('saves one changed preference without sending userId', (
    tester,
  ) async {
    await signInAs('patient');
    var preferences = _preferences();
    late FakeServer server;
    server = FakeServer()
      ..on(
        'GET',
        '/profile/notification-preferences',
        builder: (_) => preferences,
      )
      ..on(
        'PATCH',
        '/profile/notification-preferences',
        builder: (request) {
          preferences = {...preferences, ...server.jsonOf(request)};
          return preferences;
        },
      );

    await pumpScreen(
      tester,
      NotificationPreferencesScreen(session: AuthSession.instance),
      language: 'en',
    );
    await tester.tap(find.byKey(const ValueKey('notification-promotions')));
    await tester.pumpAndSettle();

    final patch = server
        .calls('PATCH', '/profile/notification-preferences')
        .single;
    expect(patch.headers['authorization'], 'Bearer test-token');
    expect(server.jsonOf(patch), {'promotions': true});
    expect(server.jsonOf(patch).containsKey('userId'), isFalse);
    expect(_switchValue(tester, 'promotions'), isTrue);
  });

  testWidgets('keeps the old value and shows an error if saving fails', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on('GET', '/profile/notification-preferences', json: _preferences())
      ..on(
        'PATCH',
        '/profile/notification-preferences',
        status: 503,
        json: {'error': 'temporarily unavailable'},
      );

    await pumpScreen(
      tester,
      NotificationPreferencesScreen(session: AuthSession.instance),
      language: 'en',
    );
    await tester.tap(find.byKey(const ValueKey('notification-promotions')));
    await tester.pumpAndSettle();

    expect(_switchValue(tester, 'promotions'), isFalse);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(
      server.calls('PATCH', '/profile/notification-preferences'),
      hasLength(1),
    );
  });

  testWidgets('shows a retry action when preferences fail to load', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on(
        'GET',
        '/profile/notification-preferences',
        status: 503,
        json: {'error': 'temporarily unavailable'},
      );

    await pumpScreen(
      tester,
      NotificationPreferencesScreen(session: AuthSession.instance),
      language: 'en',
    );
    expect(
      find.byKey(const ValueKey('retry-notification-preferences')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('retry-notification-preferences')),
    );
    await tester.pumpAndSettle();
    expect(
      server.calls('GET', '/profile/notification-preferences'),
      hasLength(2),
    );
  });
}

bool _switchValue(WidgetTester tester, String field) => tester
    .widget<SwitchListTile>(find.byKey(ValueKey('notification-$field')))
    .value;
