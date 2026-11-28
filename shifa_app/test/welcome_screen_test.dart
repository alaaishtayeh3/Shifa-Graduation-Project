import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/app/app_routes.dart';
import 'package:shifa_app/models/user_profile.dart';
import 'package:shifa_app/screens/patient/welcome_screen.dart';
import 'package:shifa_app/services/auth_session.dart';

UserProfile _userWithRole(String role) =>
    UserProfile(id: '1', name: 'Sara', email: 'sara@example.test', role: role);

void main() {
  Future<void> open(WidgetTester tester, AuthSession session) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: WelcomeScreen(session: session),
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: Text(
              'PAGE ${settings.name}${settings.arguments == null ? '' : ':${settings.arguments}'}',
            ),
          ),
          settings: settings,
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('offers one unified sign-in option without role cards', (
    tester,
  ) async {
    await open(tester, _session());

    expect(find.text('Patient Login'), findsNothing);
    expect(find.text('Pharmacy Admin Login'), findsNothing);
    expect(find.text('Platform Admin Login'), findsNothing);
    expect(find.byType(FilledButton), findsOneWidget);
  });

  testWidgets('lays out on a short desktop window without overflowing', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(home: WelcomeScreen(session: _session())),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('المتابعة كزائر'), findsOneWidget);
    expect(find.text('مرحبًا بك في شفاء'), findsOneWidget);
  });

  testWidgets('the sign-in option opens the unified login page', (
    tester,
  ) async {
    await open(tester, _session());
    await tester.tap(find.byType(FilledButton).first);
    await tester.pumpAndSettle();
    expect(find.text('PAGE ${AppRoutes.login}'), findsOneWidget);
  });

  testWidgets('create account opens the register page', (tester) async {
    await open(tester, _session());
    await tester.ensureVisible(find.text('إنشاء حساب'));
    await tester.tap(find.text('إنشاء حساب'));
    await tester.pumpAndSettle();

    expect(find.text('PAGE ${AppRoutes.register}'), findsOneWidget);
  });

  testWidgets('continue as guest opens the home page', (tester) async {
    await open(tester, _session());
    await tester.ensureVisible(find.text('المتابعة كزائر'));
    await tester.tap(find.text('المتابعة كزائر'));
    await tester.pumpAndSettle();

    expect(find.text('PAGE ${AppRoutes.patientHome}'), findsOneWidget);
  });

  testWidgets('while a saved session is being checked, no buttons flash', (
    tester,
  ) async {
    final pending = Completer<UserProfile>();
    final session = _session(
      token: 'saved',
      currentUser: (_) => pending.future,
    );
    unawaited(session.restoreSession());
    await open(tester, session);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('المتابعة كزائر'), findsNothing);

    pending.complete(_userWithRole('patient'));
    await tester.pumpAndSettle();
    expect(find.text('PAGE ${AppRoutes.patientHome}'), findsOneWidget);
  });

  testWidgets('a restored patient session skips the page and goes home', (
    tester,
  ) async {
    final session = _session(token: 'saved');
    await session.restoreSession();
    await open(tester, session);
    await tester.pumpAndSettle();

    expect(find.text('PAGE ${AppRoutes.patientHome}'), findsOneWidget);
  });

  testWidgets('a restored pharmacy admin goes to their dashboard', (
    tester,
  ) async {
    final session = _session(token: 'saved', role: 'pharmacy_admin');
    await session.restoreSession();
    await open(tester, session);
    await tester.pumpAndSettle();

    expect(
      find.text('PAGE ${AppRoutes.pharmacyAdminDashboard}'),
      findsOneWidget,
    );
  });

  testWidgets('an expired saved session shows the three options', (
    tester,
  ) async {
    final session = _session(
      token: 'expired',
      currentUser: (_) async => throw StateError('401'),
    );
    await session.restoreSession();
    await open(tester, session);

    expect(find.text('المتابعة كزائر'), findsOneWidget);
  });
}

AuthSession _session({
  String? token,
  String role = 'patient',
  Future<UserProfile> Function(String token)? currentUser,
}) => AuthSession(
  api: _FakeApi(currentUser ?? (_) async => _userWithRole(role)),
  tokenStorage: _Storage(token),
);

class _FakeApi implements AuthApi {
  _FakeApi(this._currentUser);
  final Future<UserProfile> Function(String token) _currentUser;

  @override
  Future<AuthCredentials> login({
    required String email,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<UserProfile> currentUser(String token) => _currentUser(token);
}

class _Storage implements AuthTokenStorage {
  _Storage(this.token);
  String? token;

  @override
  Future<void> delete() async => token = null;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String token) async => this.token = token;
}
