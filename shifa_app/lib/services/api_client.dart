import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/medicine.dart';
import '../models/notification_preferences.dart';
import '../models/social_providers.dart';
import '../models/user_profile.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Talks to the Shifa backend (see /backend).
///
/// Override the address with
/// `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:3000/api`
/// (needed when testing on a real phone).
class ApiClient {
  ApiClient._();

  /// The HTTP client every request goes through. Tests replace it with a fake.
  static http.Client httpClient = http.Client();

  static const _override = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_override.isNotEmpty) return _override;
    if (kIsWeb) return 'http://127.0.0.1:3000/api';
    // The Android emulator reaches the host machine at 10.0.2.2.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000/api';
    }
    return 'http://localhost:3000/api';
  }

  static const _timeout = Duration(seconds: 10);

  /// A server on a free hosting plan sleeps when nobody uses it and can take close to a
  /// minute to wake. Until it has answered once, every request waits this long instead of
  /// its usual limit.
  static const coldStartTimeout = Duration(seconds: 90);
  static bool _serverAnswered = false;

  /// The time limit for a request whose usual limit is [normal].
  static Duration timeoutFor(Duration normal) =>
      _serverAnswered || normal > coldStartTimeout ? normal : coldStartTimeout;

  /// Called after any answer from the server, so later requests use their usual limits.
  static void markServerAnswered() => _serverAnswered = true;

  /// Starts waking the server as soon as the app opens. Errors are ignored: the pages
  /// report their own.
  static Future<void> wakeUp() async {
    try {
      await httpClient.get(Uri.parse('$baseUrl/health')).timeout(coldStartTimeout);
      markServerAnswered();
    } catch (_) {}
  }

  static Future<List<Medicine>> fetchMedicines([String search = '']) async {
    final rows = await _getList('/medicines', {'search': search});
    return rows.map(Medicine.fromJson).toList();
  }

  static Future<List<PharmacyOffer>> fetchOffers(String medicineId) async {
    final rows = await fetchOfferRows(medicineId);
    return rows.map(PharmacyOffer.fromJson).toList();
  }

  /// Returns offer rows without applying [PharmacyOffer.fromJson] defaults.
  /// Comparison UI uses this to distinguish missing price/availability fields
  /// from explicit values until the backend contract is strengthened.
  static Future<List<Map<String, dynamic>>> fetchOfferRows(String medicineId) =>
      _getList('/medicines/$medicineId/offers');

  static Future<List<PharmacyOffer>> fetchPharmacies() async {
    final rows = await _getList('/pharmacies');
    return rows.map(PharmacyOffer.fromJson).toList();
  }

  static Future<AuthCredentials> login({
    required String email,
    required String password,
  }) async {
    final data = await _postObject('/auth/login', {
      'email': email,
      'password': password,
    });
    final token = data['token'];
    final user = data['user'];
    if (token is! String || user is! Map<String, dynamic>) {
      throw const ApiException('استجابة تسجيل الدخول غير صالحة.');
    }
    return AuthCredentials(token: token, user: UserProfile.fromJson(user));
  }

  static Future<AuthCredentials> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final data = await _postObject('/auth/register', {
      'name': name,
      'email': email,
      'password': password,
    });
    final token = data['token'];
    final user = data['user'];
    if (token is! String || user is! Map<String, dynamic>) {
      throw const ApiException('استجابة إنشاء الحساب غير صالحة.');
    }
    return AuthCredentials(token: token, user: UserProfile.fromJson(user));
  }

  /// Which of the Google/Facebook buttons the server has set up.
  static Future<SocialProviders> fetchSocialProviders() async =>
      SocialProviders.fromJson(await _getObject('/auth/providers'));

  /// [idToken] is the Google ID token the app received from Google Sign-In.
  static Future<AuthCredentials> loginWithGoogle(String idToken) =>
      _socialLogin('/auth/google', {'idToken': idToken});

  /// [accessToken] is the access token the app received from Facebook Login.
  static Future<AuthCredentials> loginWithFacebook(String accessToken) =>
      _socialLogin('/auth/facebook', {'accessToken': accessToken});

  static Future<AuthCredentials> _socialLogin(
    String path,
    Map<String, dynamic> body,
  ) async {
    final data = await _postObject(path, body);
    final token = data['token'];
    final user = data['user'];
    if (token is! String || user is! Map<String, dynamic>) {
      throw const ApiException('استجابة تسجيل الدخول غير صالحة.');
    }
    return AuthCredentials(token: token, user: UserProfile.fromJson(user));
  }

  static Future<UserProfile> fetchCurrentUser(String token) async {
    final data = await _getObject('/auth/me', token: token);
    return UserProfile.fromJson(data);
  }

  static Future<UserProfile> fetchProfile(String token) async =>
      UserProfile.fromJson(await _getObject('/profile', token: token));

  static Future<UserProfile> updateProfile(
    String token,
    Map<String, dynamic> changes,
  ) async => UserProfile.fromJson(
    await _patchObject('/profile', changes, token: token),
  );

  static Future<NotificationPreferences> fetchNotificationPreferences(
    String token,
  ) async => NotificationPreferences.fromJson(
    await _getObject('/profile/notification-preferences', token: token),
  );

  static Future<NotificationPreferences> updateNotificationPreferences(
    String token,
    Map<String, bool> changes,
  ) async => NotificationPreferences.fromJson(
    await _patchObject(
      '/profile/notification-preferences',
      changes,
      token: token,
    ),
  );

  static Future<void> changePassword({
    required String token,
    required String currentPassword,
    required String newPassword,
  }) async {
    await _postObject(
      '/profile/change-password',
      {'currentPassword': currentPassword, 'newPassword': newPassword},
      token: token,
      preserveServerError: true,
    );
  }

  static Future<Map<String, dynamic>> _postObject(
    String path,
    Map<String, dynamic> body, {
    String? token,
    bool preserveServerError = false,
  }) async {
    try {
      final response = await httpClient
          .post(
            Uri.parse('$baseUrl$path'),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode(body),
          )
          .timeout(timeoutFor(_timeout));
      markServerAnswered();
      return _decodeObject(response, preserveServerError: preserveServerError);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        'انتهت مهلة الاتصال بالخادم.',
      );
    } catch (_) {
      throw const ApiException(
        'تعذّر الاتصال بالخادم. تأكد من تشغيله ثم حاول مرة أخرى.',
      );
    }
  }

  static Future<Map<String, dynamic>> _getObject(
    String path, {
    String? token,
  }) async {
    try {
      final response = await httpClient
          .get(
            Uri.parse('$baseUrl$path'),
            headers: {if (token != null) 'Authorization': 'Bearer $token'},
          )
          .timeout(timeoutFor(_timeout));
      markServerAnswered();
      return _decodeObject(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        'انتهت مهلة الاتصال بالخادم.',
      );
    } catch (_) {
      throw const ApiException(
        'تعذّر الاتصال بالخادم. تأكد من تشغيله ثم حاول مرة أخرى.',
      );
    }
  }

  static Future<Map<String, dynamic>> _patchObject(
    String path,
    Map<String, dynamic> body, {
    required String token,
  }) async {
    try {
      final response = await httpClient
          .patch(
            Uri.parse('$baseUrl$path'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(timeoutFor(_timeout));
      markServerAnswered();
      return _decodeObject(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        'تعذر الاتصال بالخادم قبل انتهاء المهلة.',
      );
    } catch (_) {
      throw const ApiException(
        'تعذر الاتصال بالخادم. تأكد من تشغيله ثم حاول مرة أخرى.',
      );
    }
  }

  static Map<String, dynamic> _decodeObject(
    http.Response response, {
    bool preserveServerError = false,
  }) {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = decoded is Map<String, dynamic> ? decoded['error'] : null;
      if (preserveServerError && message is String && message.isNotEmpty) {
        throw ApiException(message, statusCode: response.statusCode);
      }
      throw ApiException(
        _authErrorMessage(response.statusCode, message),
        statusCode: response.statusCode,
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw const ApiException('استجابة الخادم غير صالحة.');
    }
    return decoded;
  }

  static String _authErrorMessage(int statusCode, Object? serverMessage) {
    if (statusCode == 400) {
      return 'تحقق من البريد الإلكتروني وكلمة المرور.';
    }
    if (statusCode == 401) {
      return 'البريد أو كلمة المرور غير صحيحة، أو انتهت الجلسة.';
    }
    if (statusCode == 404) {
      return 'لم نعثر على بيانات المستخدم.';
    }
    if (statusCode == 403) {
      return serverMessage == 'This account is suspended'
          ? 'تم إيقاف هذا الحساب. تواصل مع إدارة المنصة.'
          : 'لا تملك صلاحية للوصول.';
    }
    if (statusCode == 409) return 'هذا البريد الإلكتروني مسجّل مسبقًا.';
    if (statusCode == 429) {
      return 'محاولات كثيرة. انتظر بضع دقائق ثم أعد المحاولة.';
    }
    return 'خطأ من الخادم ($statusCode).';
  }

  static Future<List<Map<String, dynamic>>> _getList(
    String path, [
    Map<String, String>? query,
  ]) async {
    final uri = Uri.parse('$baseUrl$path').replace(
      queryParameters: query == null || query.values.every((v) => v.isEmpty)
          ? null
          : query,
    );
    try {
      final response = await httpClient.get(uri).timeout(timeoutFor(_timeout));
      markServerAnswered();
      if (response.statusCode != 200) {
        throw ApiException('خطأ من الخادم (${response.statusCode}).');
      }
      final body = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
      return body.cast<Map<String, dynamic>>();
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('انتهت مهلة الاتصال بالخادم.');
    } catch (_) {
      throw const ApiException(
        'تعذّر الاتصال بالخادم. تأكد من تشغيله ثم حاول مرة أخرى.',
      );
    }
  }
}
