import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/social_providers.dart';
import '../models/user_profile.dart';
import 'api_client.dart';
import 'api_http.dart';

enum AuthSessionStatus { restoring, signedOut, signedIn, error }

abstract interface class AuthApi {
  Future<AuthCredentials> login({
    required String email,
    required String password,
  });

  Future<UserProfile> currentUser(String token);
}

/// The Google and Facebook calls, kept apart from [AuthApi] so it stays small.
abstract interface class SocialAuthApi {
  Future<SocialProviders> providers();
  Future<AuthCredentials> loginWithGoogle(String idToken);
  Future<AuthCredentials> loginWithFacebook(String accessToken);
}

abstract interface class AuthTokenStorage {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> delete();
}

class SecureAuthTokenStorage implements AuthTokenStorage {
  SecureAuthTokenStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'shifa.auth.token';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _tokenKey);

  @override
  Future<void> write(String token) =>
      _storage.write(key: _tokenKey, value: token);

  @override
  Future<void> delete() => _storage.delete(key: _tokenKey);
}

class _ApiAuth implements AuthApi, SocialAuthApi {
  @override
  Future<AuthCredentials> login({
    required String email,
    required String password,
  }) => ApiClient.login(email: email, password: password);

  @override
  Future<UserProfile> currentUser(String token) =>
      ApiClient.fetchCurrentUser(token);

  @override
  Future<SocialProviders> providers() => ApiClient.fetchSocialProviders();

  @override
  Future<AuthCredentials> loginWithGoogle(String idToken) =>
      ApiClient.loginWithGoogle(idToken);

  @override
  Future<AuthCredentials> loginWithFacebook(String accessToken) =>
      ApiClient.loginWithFacebook(accessToken);
}

class AuthSession extends ChangeNotifier {
  AuthSession({
    AuthApi? api,
    SocialAuthApi? socialApi,
    AuthTokenStorage? tokenStorage,
  }) : _api = api ?? _ApiAuth(),
       _socialApi = socialApi ?? _ApiAuth(),
       _tokenStorage = tokenStorage ?? SecureAuthTokenStorage();

  /// The session shared by the whole app. Tests replace it with one backed by fakes.
  static AuthSession instance = AuthSession();

  final AuthApi _api;
  final SocialAuthApi _socialApi;
  final AuthTokenStorage _tokenStorage;

  AuthSessionStatus _status = AuthSessionStatus.signedOut;
  UserProfile? _user;
  String? _activeToken;
  String? _errorMessage;
  bool _busy = false;
  bool _restoreInProgress = false;
  Timer? _expiryTimer;

  AuthSessionStatus get status => _status;
  UserProfile? get user => _user;

  /// Keeps the account summary current after a successful profile edit.
  void applyProfile(UserProfile profile) {
    if (_user?.id != profile.id) return;
    _user = profile;
    notifyListeners();
  }

  /// The login token, for calls that need a logged-in user. Null when signed out.
  String? get token => _activeToken;
  String? get errorMessage => _errorMessage;
  bool get isBusy => _busy;
  bool get isAuthenticated => _status == AuthSessionStatus.signedIn;

  Future<void> restoreSession() async {
    if (_restoreInProgress || isAuthenticated) return;
    _restoreInProgress = true;
    _status = AuthSessionStatus.restoring;
    _errorMessage = null;
    notifyListeners();

    try {
      final token = await _tokenStorage.read();
      if (token == null || token.isEmpty) {
        _user = null;
        _status = AuthSessionStatus.signedOut;
        return;
      }

      final user = await _api.currentUser(token);
      _activeToken = token;
      _user = user;
      _status = AuthSessionStatus.signedIn;
      _scheduleExpiryCheck(token);
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 404) {
        await _clearExpiredToken();
        _status = _errorMessage == null
            ? AuthSessionStatus.signedOut
            : AuthSessionStatus.error;
      } else {
        _errorMessage = error.message;
        _status = AuthSessionStatus.error;
      }
    } catch (_) {
      _errorMessage = 'تعذّر التحقق من جلسة الدخول. تحقق من الاتصال بالخادم.';
      _status = AuthSessionStatus.error;
    } finally {
      _restoreInProgress = false;
      notifyListeners();
    }
  }

  /// With [rememberMe] off the token is kept in memory only, so the next app start is signed out.
  Future<void> signIn({
    required String email,
    required String password,
    bool rememberMe = true,
  }) => _signInWith(
    () => _api.login(email: email.trim(), password: password),
    rememberMe,
  );

  /// [idToken] is the ID token Google Sign-In gave the app.
  Future<void> signInWithGoogle(String idToken, {bool rememberMe = true}) =>
      _signInWith(() => _socialApi.loginWithGoogle(idToken), rememberMe);

  /// [accessToken] is the access token Facebook Login gave the app.
  Future<void> signInWithFacebook(
    String accessToken, {
    bool rememberMe = true,
  }) =>
      _signInWith(() => _socialApi.loginWithFacebook(accessToken), rememberMe);

  /// Which social buttons the server supports. Nothing is offered if it cannot be asked.
  Future<SocialProviders> loadSocialProviders() async {
    try {
      return await _socialApi.providers();
    } catch (_) {
      return SocialProviders.none;
    }
  }

  Future<void> _signInWith(
    Future<AuthCredentials> Function() authenticate,
    bool rememberMe,
  ) async {
    _busy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final credentials = await authenticate();
      if (rememberMe) {
        await _tokenStorage.write(credentials.token);
      } else {
        await _tokenStorage.delete();
      }
      final user = await _api.currentUser(credentials.token);
      _activeToken = credentials.token;
      _user = user;
      _status = AuthSessionStatus.signedIn;
      _scheduleExpiryCheck(credentials.token);
    } on ApiException catch (error) {
      _errorMessage = error.message;
      if (error.statusCode == 401 || error.statusCode == 404) {
        await _clearExpiredToken();
        _errorMessage = error.message;
      }
      _status = AuthSessionStatus.signedOut;
      rethrow;
    } catch (_) {
      _errorMessage =
          'تعذّر إكمال تسجيل الدخول. تحقق من الاتصال وتخزين الجلسة.';
      _status = AuthSessionStatus.signedOut;
      rethrow;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Creates a patient account and signs in with it.
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    _busy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final credentials = await ApiClient.register(
        name: name.trim(),
        email: email.trim(),
        password: password,
      );
      await _tokenStorage.write(credentials.token);
      _activeToken = credentials.token;
      _user = credentials.user;
      _status = AuthSessionStatus.signedIn;
      _scheduleExpiryCheck(credentials.token);
    } on ApiException catch (error) {
      _errorMessage = error.message;
      _status = AuthSessionStatus.signedOut;
      rethrow;
    } catch (_) {
      _errorMessage = 'تعذّر إنشاء الحساب. تحقق من الاتصال وتخزين الجلسة.';
      _status = AuthSessionStatus.signedOut;
      rethrow;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Ends every other session of this account. The server answers with a new
  /// token for this device, kept the same way the old one was.
  Future<void> signOutEverywhere() async {
    final current = _activeToken;
    if (current == null) return;
    final answer = await ApiHttp.send('POST', '/profile/sign-out-everywhere');
    final fresh = answer is Map ? answer['token'] : null;
    if (fresh is! String || fresh.isEmpty) {
      throw const ApiException('Unexpected answer from the server.');
    }
    final stored = await _tokenStorage.read();
    if (stored != null && stored.isNotEmpty) await _tokenStorage.write(fresh);
    _activeToken = fresh;
    _scheduleExpiryCheck(fresh);
    notifyListeners();
  }

  Future<void> signOut() async {
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _tokenStorage.delete();
      _expiryTimer?.cancel();
      _activeToken = null;
      _user = null;
      _status = AuthSessionStatus.signedOut;
    } catch (_) {
      _errorMessage = 'تعذّر إنهاء الجلسة من التخزين الآمن.';
      rethrow;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _clearExpiredToken() async {
    try {
      await _tokenStorage.delete();
      _expiryTimer?.cancel();
      _activeToken = null;
      _user = null;
      _errorMessage = null;
    } catch (_) {
      _errorMessage = 'تعذّر حذف رمز الجلسة المنتهية من التخزين الآمن.';
    }
  }

  void _scheduleExpiryCheck(String token) {
    _expiryTimer?.cancel();
    final expiry = _jwtExpiry(token);
    if (expiry == null) return;

    final remaining = expiry.difference(DateTime.now());
    final delay = remaining.isNegative || remaining == Duration.zero
        ? const Duration(minutes: 1)
        : remaining;
    _expiryTimer = Timer(delay, () => unawaited(_revalidateAtExpiry(token)));
  }

  Future<void> _revalidateAtExpiry(String token) async {
    if (_activeToken != token || !isAuthenticated) return;
    _status = AuthSessionStatus.restoring;
    notifyListeners();

    try {
      _user = await _api.currentUser(token);
      _status = AuthSessionStatus.signedIn;
      _scheduleExpiryCheck(token);
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 404) {
        await _clearExpiredToken();
        _status = _errorMessage == null
            ? AuthSessionStatus.signedOut
            : AuthSessionStatus.error;
      } else {
        _user = null;
        _errorMessage = error.message;
        _status = AuthSessionStatus.error;
      }
    } catch (_) {
      _user = null;
      _errorMessage = 'تعذّرت إعادة التحقق من جلسة الدخول.';
      _status = AuthSessionStatus.error;
    } finally {
      notifyListeners();
    }
  }

  DateTime? _jwtExpiry(String token) {
    final segments = token.split('.');
    if (segments.length != 3) return null;
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(segments[1]))),
      );
      if (payload is! Map<String, dynamic> || payload['exp'] is! num) {
        return null;
      }
      final seconds = (payload['exp'] as num).toInt();
      return DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    super.dispose();
  }
}
