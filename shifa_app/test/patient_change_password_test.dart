import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shifa_app/screens/patient/account_screen.dart';
import 'package:shifa_app/screens/patient/change_password_screen.dart';
import 'package:shifa_app/services/api_client.dart';
import 'package:shifa_app/services/auth_session.dart';

import 'support/test_support.dart';

void main() {
  testWidgets('shows Arabic password validation labels and success state', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on(
        'POST',
        '/profile/change-password',
        json: {'message': 'Password changed successfully'},
      );
    await pumpScreen(
      tester,
      ChangePasswordScreen(session: AuthSession.instance),
      language: 'ar',
    );

    expect(find.text('تغيير كلمة المرور'), findsOneWidget);
    expect(find.text('كلمة المرور الحالية'), findsOneWidget);
    expect(find.text('كلمة المرور الجديدة'), findsOneWidget);
    expect(find.text('تأكيد كلمة المرور الجديدة'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('submit-password-change')));
    await tester.pumpAndSettle();
    expect(find.text('أدخل كلمة المرور.'), findsNWidgets(3));
    expect(server.requests, isEmpty);

    await tester.enterText(
      find.byKey(const ValueKey('current-password')),
      'currentPass1',
    );
    await tester.enterText(find.byKey(const ValueKey('new-password')), 'short');
    await tester.enterText(
      find.byKey(const ValueKey('confirm-password')),
      'short',
    );
    await tester.tap(find.byKey(const ValueKey('submit-password-change')));
    await tester.pumpAndSettle();
    expect(
      find.text('يجب ألا تقل كلمة المرور الجديدة عن 8 أحرف.'),
      findsOneWidget,
    );
    expect(server.requests, isEmpty);

    await tester.enterText(
      find.byKey(const ValueKey('new-password')),
      'newPassword2',
    );
    await tester.enterText(
      find.byKey(const ValueKey('confirm-password')),
      'differentPass2',
    );
    await tester.tap(find.byKey(const ValueKey('submit-password-change')));
    await tester.pumpAndSettle();
    expect(find.text('كلمتا المرور غير متطابقتين.'), findsOneWidget);
    expect(server.requests, isEmpty);

    final tooLong = 'a' * 73;
    await tester.enterText(find.byKey(const ValueKey('new-password')), tooLong);
    await tester.enterText(
      find.byKey(const ValueKey('confirm-password')),
      tooLong,
    );
    await tester.tap(find.byKey(const ValueKey('submit-password-change')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'يجب ألا يتجاوز طول كلمة المرور الجديدة 72 بايتًا بترميز UTF-8.',
      ),
      findsOneWidget,
    );
    expect(server.requests, isEmpty);

    await tester.enterText(
      find.byKey(const ValueKey('new-password')),
      'newPassword2',
    );
    await tester.enterText(
      find.byKey(const ValueKey('confirm-password')),
      'newPassword2',
    );
    await tester.tap(find.byKey(const ValueKey('submit-password-change')));
    await tester.pumpAndSettle();
    expect(find.text('تم تغيير كلمة المرور بنجاح.'), findsOneWidget);
    expect(server.calls('POST', '/profile/change-password'), hasLength(1));
  });

  testWidgets('localizes an incorrect current password error to Arabic', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on(
        'POST',
        '/profile/change-password',
        status: 401,
        json: {
          'error': 'Current password is incorrect or no local password is configured',
        },
      );
    await pumpScreen(
      tester,
      ChangePasswordScreen(session: AuthSession.instance),
      language: 'ar',
    );

    await tester.enterText(
      find.byKey(const ValueKey('current-password')),
      'wrongCurrent1',
    );
    await tester.enterText(
      find.byKey(const ValueKey('new-password')),
      'newPassword2',
    );
    await tester.enterText(
      find.byKey(const ValueKey('confirm-password')),
      'newPassword2',
    );
    await tester.tap(find.byKey(const ValueKey('submit-password-change')));
    await tester.pumpAndSettle();

    expect(find.text('كلمة المرور الحالية غير صحيحة.'), findsOneWidget);
    expect(server.calls('POST', '/profile/change-password'), hasLength(1));
  });

  testWidgets('account opens the password change screen for a signed-in user', (
    tester,
  ) async {
    await signInAs('patient');
    await pumpScreen(tester, const PatientAccountScreen(), language: 'en');

    final link = find.text('Change password');
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();

    expect(find.byType(ChangePasswordScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('current-password')), findsOneWidget);
    expect(find.byKey(const ValueKey('new-password')), findsOneWidget);
    expect(find.byKey(const ValueKey('confirm-password')), findsOneWidget);
  });

  testWidgets(
    'validates required, matching, and backend password limits locally',
    (tester) async {
      await signInAs('patient');
      final server = FakeServer();
      await pumpScreen(
        tester,
        ChangePasswordScreen(session: AuthSession.instance),
        language: 'en',
      );

      await tester.tap(find.byKey(const ValueKey('submit-password-change')));
      await tester.pumpAndSettle();
      expect(find.text('Enter your password.'), findsNWidgets(3));
      expect(server.requests.length, 0);

      await tester.enterText(
        find.byKey(const ValueKey('current-password')),
        'currentPass1',
      );
      await tester.enterText(
        find.byKey(const ValueKey('new-password')),
        'short',
      );
      await tester.enterText(
        find.byKey(const ValueKey('confirm-password')),
        'different',
      );
      await tester.tap(find.byKey(const ValueKey('submit-password-change')));
      await tester.pumpAndSettle();
      expect(
        find.text('The new password must be at least 8 characters.'),
        findsOneWidget,
      );
      expect(find.text('The passwords do not match.'), findsOneWidget);
      expect(server.requests.length, 0);

      final tooLong = 'a' * 73;
      await tester.enterText(
        find.byKey(const ValueKey('new-password')),
        tooLong,
      );
      await tester.enterText(
        find.byKey(const ValueKey('confirm-password')),
        tooLong,
      );
      await tester.tap(find.byKey(const ValueKey('submit-password-change')));
      await tester.pumpAndSettle();
      expect(
        find.text('The new password must be at most 72 UTF-8 bytes.'),
        findsOneWidget,
      );
      expect(server.requests.length, 0);

      await tester.enterText(
        find.byKey(const ValueKey('new-password')),
        'currentPass1',
      );
      await tester.enterText(
        find.byKey(const ValueKey('confirm-password')),
        'currentPass1',
      );
      await tester.tap(find.byKey(const ValueKey('submit-password-change')));
      await tester.pumpAndSettle();
      expect(
        find.text('Choose a new password that differs from your current one.'),
        findsOneWidget,
      );
      expect(server.requests.length, 0);
    },
  );

  testWidgets('sends authenticated password fields and shows success', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on(
        'POST',
        '/profile/change-password',
        json: {'message': 'Password changed successfully'},
      );
    await pumpScreen(
      tester,
      ChangePasswordScreen(session: AuthSession.instance),
      language: 'en',
    );

    await tester.enterText(
      find.byKey(const ValueKey('current-password')),
      'currentPass1',
    );
    await tester.enterText(
      find.byKey(const ValueKey('new-password')),
      'newPassword2',
    );
    await tester.enterText(
      find.byKey(const ValueKey('confirm-password')),
      'newPassword2',
    );
    await tester.tap(find.byKey(const ValueKey('submit-password-change')));
    await tester.pumpAndSettle();

    final request = server.calls('POST', '/profile/change-password').single;
    expect(request.headers['authorization'], 'Bearer test-token');
    expect(request.headers['content-type'], 'application/json');
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    expect(body.keys.toSet(), {'currentPassword', 'newPassword'});
    expect(body['currentPassword'] == 'currentPass1', isTrue);
    expect(body['newPassword'] == 'newPassword2', isTrue);
    expect(request.body.contains('userId'), isFalse);
    expect(find.text('Password changed successfully.'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('new-password')))
          .controller!
          .text,
      isEmpty,
    );
  });

  testWidgets('shows the backend message for an incorrect current password', (
    tester,
  ) async {
    await signInAs('patient');
    final fakeServer = FakeServer();
    fakeServer.on(
      'POST',
      '/profile/change-password',
      status: 401,
      json: {
        'error':
            'Current password is incorrect or no local password is configured',
      },
    );
    await pumpScreen(
      tester,
      ChangePasswordScreen(session: AuthSession.instance),
      language: 'en',
    );

    await tester.enterText(
      find.byKey(const ValueKey('current-password')),
      'wrongCurrent1',
    );
    await tester.enterText(
      find.byKey(const ValueKey('new-password')),
      'newPassword2',
    );
    await tester.enterText(
      find.byKey(const ValueKey('confirm-password')),
      'newPassword2',
    );
    await tester.tap(find.byKey(const ValueKey('submit-password-change')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Current password is incorrect or no local password is configured',
      ),
      findsOneWidget,
    );
  });

  testWidgets('disables submission and shows progress while saving', (
    tester,
  ) async {
    await signInAs('patient');
    final previousClient = ApiClient.httpClient;
    final response = Completer<http.Response>();
    ApiClient.httpClient = MockClient((_) => response.future);
    addTearDown(() => ApiClient.httpClient = previousClient);
    await pumpScreen(
      tester,
      ChangePasswordScreen(session: AuthSession.instance),
      language: 'en',
    );

    await tester.enterText(
      find.byKey(const ValueKey('current-password')),
      'currentPass1',
    );
    await tester.enterText(
      find.byKey(const ValueKey('new-password')),
      'newPassword2',
    );
    await tester.enterText(
      find.byKey(const ValueKey('confirm-password')),
      'newPassword2',
    );
    await tester.tap(find.byKey(const ValueKey('submit-password-change')));
    await tester.pump();

    final button = tester.widget<FilledButton>(
      find.byKey(const ValueKey('submit-password-change')),
    );
    expect(button.onPressed, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    response.complete(
      http.Response(
        jsonEncode({'message': 'Password changed successfully'}),
        200,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Password changed successfully.'), findsOneWidget);
  });
}
