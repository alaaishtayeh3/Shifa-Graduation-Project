import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/user_profile.dart';
import 'package:shifa_app/services/api_client.dart';
import 'package:shifa_app/services/auth_session.dart';

void main() {
  test(
    'sign in stores the JWT and publishes the user returned by /me',
    () async {
      final api = _FakeAuthApi()..profile = _user;
      final storage = _MemoryTokenStorage();
      final session = AuthSession(api: api, tokenStorage: storage);

      await session.signIn(email: 'patient@example.test', password: 'password');

      expect(session.status, AuthSessionStatus.signedIn);
      expect(session.user?.name, 'Patient One');
      expect(storage.token, 'jwt-token');
      expect(api.currentUserTokens, ['jwt-token']);

      await session.signOut();
      expect(session.status, AuthSessionStatus.signedOut);
      expect(session.user, isNull);
      expect(storage.token, isNull);
    },
  );

  test('restoration removes an expired or rejected session token', () async {
    final api = _FakeAuthApi()
      ..currentUserError = const ApiException('expired', statusCode: 401);
    final storage = _MemoryTokenStorage()..token = 'expired-token';
    final session = AuthSession(api: api, tokenStorage: storage);

    await session.restoreSession();

    expect(session.status, AuthSessionStatus.signedOut);
    expect(session.user, isNull);
    expect(storage.token, isNull);
  });

  test('restoration loads the current user for a valid saved token', () async {
    final api = _FakeAuthApi()..profile = _user;
    final storage = _MemoryTokenStorage()..token = 'saved-token';
    final session = AuthSession(api: api, tokenStorage: storage);

    await session.restoreSession();

    expect(session.status, AuthSessionStatus.signedIn);
    expect(session.user?.email, _user.email);
    expect(api.currentUserTokens, ['saved-token']);
  });

  test('clears a JWT rejected after its expiry while the app is open', () async {
    final api = _FakeAuthApi()
      ..profile = _user
      ..token = _jwtExpiringSoon();
    final storage = _MemoryTokenStorage();
    final session = AuthSession(api: api, tokenStorage: storage);

    await session.signIn(email: _user.email, password: 'password');
    api.currentUserError = const ApiException('expired', statusCode: 401);
    await Future<void>.delayed(const Duration(seconds: 3));

    expect(session.status, AuthSessionStatus.signedOut);
    expect(session.user, isNull);
    expect(storage.token, isNull);
    session.dispose();
  });
}

String _jwtExpiringSoon() {
  final expiresAt =
      DateTime.now().add(const Duration(seconds: 2)).millisecondsSinceEpoch ~/ 1000;
  final payload = base64Url
      .encode(utf8.encode(jsonEncode({'exp': expiresAt})))
      .replaceAll('=', '');
  return 'header.$payload.signature';
}

const _user = UserProfile(
  id: '17',
  name: 'Patient One',
  email: 'patient@example.test',
  role: 'patient',
);

class _MemoryTokenStorage implements AuthTokenStorage {
  String? token;

  @override
  Future<void> delete() async => token = null;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String token) async => this.token = token;
}

class _FakeAuthApi implements AuthApi {
  String token = 'jwt-token';
  UserProfile? profile;
  ApiException? currentUserError;
  final currentUserTokens = <String>[];

  @override
  Future<AuthCredentials> login({
    required String email,
    required String password,
  }) async => AuthCredentials(token: token, user: _user);

  @override
  Future<UserProfile> currentUser(String token) async {
    currentUserTokens.add(token);
    final error = currentUserError;
    if (error != null) throw error;
    return profile!;
  }
}
