import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/account_role.dart';
import 'package:shifa_app/models/user_profile.dart';
import 'package:shifa_app/screens/patient/login_screen.dart';
import 'package:shifa_app/services/api_client.dart';
import 'package:shifa_app/services/auth_session.dart';

void main() {
  for (final role in AccountRole.all) {
    testWidgets('signs in a ${role.id} account to its dashboard', (
      tester,
    ) async {
      final storage = _Storage();
      final session = _session(role.id, storage);
      await _open(tester, role.id, session);
      await _submit(tester);
      expect(find.text('PAGE ${role.dashboardRoute}'), findsOneWidget);
      expect(session.user?.role, role.id);
    });
  }

  testWidgets('rejects a role mismatch and clears the authenticated session', (
    tester,
  ) async {
    final storage = _Storage();
    final session = _session('patient', storage);
    await _open(tester, 'pharmacy_admin', session);
    await _submit(tester);

    expect(find.textContaining('لا يطابق خيار تسجيل الدخول'), findsOneWidget);
    expect(find.textContaining('PAGE '), findsNothing);
    expect(session.isAuthenticated, isFalse);
    expect(session.user, isNull);
    expect(storage.token, isNull);
  });

  testWidgets('keeps invalid credentials on the login screen', (tester) async {
    final storage = _Storage();
    final session = _session(
      'patient',
      storage,
      loginError: const ApiException('Invalid credentials', statusCode: 401),
    );
    await _open(tester, 'patient', session);
    await _submit(tester);

    expect(find.text('Invalid credentials'), findsOneWidget);
    expect(find.textContaining('PAGE '), findsNothing);
    expect(session.isAuthenticated, isFalse);
    expect(storage.token, isNull);
  });
}

Future<void> _open(
  WidgetTester tester,
  String role,
  AuthSession session,
) async {
  await tester.binding.setSurfaceSize(const Size(390, 844));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: LoginScreen(selectedRole: role, session: session),
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => Scaffold(body: Text('PAGE ${settings.name}')),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _submit(WidgetTester tester) async {
  await tester.enterText(
    find.byType(TextFormField).at(0),
    'person@example.test',
  );
  await tester.enterText(find.byType(TextFormField).at(1), 'password');
  await tester.tap(find.text('تسجيل الدخول'));
  await tester.pumpAndSettle();
}

AuthSession _session(
  String actualRole,
  _Storage storage, {
  ApiException? loginError,
}) => AuthSession(
  api: _RoleApi(actualRole, loginError: loginError),
  tokenStorage: storage,
);

class _RoleApi implements AuthApi {
  _RoleApi(this.role, {this.loginError});
  final String role;
  final ApiException? loginError;

  UserProfile get _profile => UserProfile(
    id: '9',
    name: 'Test User',
    email: 'person@example.test',
    role: role,
  );

  @override
  Future<AuthCredentials> login({
    required String email,
    required String password,
  }) async {
    if (loginError != null) throw loginError!;
    return const AuthCredentials(
      token: 'test-token',
      user: UserProfile(
        id: '9',
        name: 'Test User',
        email: 'person@example.test',
        role: 'patient',
      ),
    );
  }

  @override
  Future<UserProfile> currentUser(String token) async => _profile;
}

class _Storage implements AuthTokenStorage {
  String? token;

  @override
  Future<void> delete() async => token = null;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String token) async => this.token = token;
}
