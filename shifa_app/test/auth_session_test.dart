import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/social_providers.dart';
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

  test('signing in without remember me keeps the token out of storage', () async {
    final api = _FakeAuthApi()..profile = _user;
    final storage = _MemoryTokenStorage()..token = 'old-token';
    final session = AuthSession(api: api, tokenStorage: storage);

    await session.signIn(
      email: 'patient@example.test',
      password: 'password',
      rememberMe: false,
    );

    expect(session.status, AuthSessionStatus.signedIn);
    expect(session.token, 'jwt-token');
    expect(storage.token, isNull);
  });

  test('Google and Facebook sign-in send their token and store the session', () async {
    final api = _FakeAuthApi()..profile = _user;
    final social = _FakeSocialApi();
    final storage = _MemoryTokenStorage();
    final session = AuthSession(api: api, socialApi: social, tokenStorage: storage);

    await session.signInWithGoogle('google-id-token');
    expect(social.sent, ['google:google-id-token']);
    expect(session.status, AuthSessionStatus.signedIn);
    expect(session.user?.name, 'Patient One');
    expect(storage.token, 'social-jwt');

    await session.signOut();
    await session.signInWithFacebook('fb-access-token', rememberMe: false);
    expect(social.sent.last, 'facebook:fb-access-token');
    expect(session.isAuthenticated, isTrue);
    expect(storage.token, isNull);
  });

  test('a refused social sign-in leaves the user signed out and reports the status', () async {
    final social = _FakeSocialApi()
      ..error = const ApiException('staff', statusCode: 403);
    final session = AuthSession(
      api: _FakeAuthApi()..profile = _user,
      socialApi: social,
      tokenStorage: _MemoryTokenStorage(),
    );

    await expectLater(
      session.signInWithGoogle('token'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 403)),
    );
    expect(session.status, AuthSessionStatus.signedOut);
    expect(session.user, isNull);
  });

  test('providers come from the server, and none are offered if it cannot be asked', () async {
    final social = _FakeSocialApi()
      ..providersResult = const SocialProviders(googleClientId: 'g-id', facebookAppId: 'f-id');
    final session = AuthSession(
      api: _FakeAuthApi(),
      socialApi: social,
      tokenStorage: _MemoryTokenStorage(),
    );

    final loaded = await session.loadSocialProviders();
    expect(loaded.google && loaded.facebook, isTrue);

    social.providersError = const ApiException('down');
    final offline = await session.loadSocialProviders();
    expect(offline.any, isFalse);
  });

  test('providers JSON only enables a provider that is switched on and has an id', () {
    final parsed = SocialProviders.fromJson({
      'google': {'enabled': true, 'clientId': 'g-id'},
      'facebook': {'enabled': false, 'appId': null},
    });
    expect(parsed.google, isTrue);
    expect(parsed.googleClientId, 'g-id');
    expect(parsed.facebook, isFalse);
    expect(SocialProviders.fromJson({}).any, isFalse);
  });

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

class _FakeSocialApi implements SocialAuthApi {
  SocialProviders providersResult = SocialProviders.none;
  ApiException? error;
  ApiException? providersError;
  final sent = <String>[];

  @override
  Future<SocialProviders> providers() async {
    final failure = providersError;
    if (failure != null) throw failure;
    return providersResult;
  }

  @override
  Future<AuthCredentials> loginWithGoogle(String idToken) async {
    sent.add('google:$idToken');
    final failure = error;
    if (failure != null) throw failure;
    return const AuthCredentials(token: 'social-jwt', user: _user);
  }

  @override
  Future<AuthCredentials> loginWithFacebook(String accessToken) async {
    sent.add('facebook:$accessToken');
    final failure = error;
    if (failure != null) throw failure;
    return const AuthCredentials(token: 'social-jwt', user: _user);
  }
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
