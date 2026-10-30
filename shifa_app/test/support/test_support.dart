import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shifa_app/app/app_router.dart';
import 'package:shifa_app/l10n/app_locale.dart';
import 'package:shifa_app/models/user_profile.dart';
import 'package:shifa_app/services/api_client.dart';
import 'package:shifa_app/services/auth_session.dart';

/// A pretend Shifa server. Register the answers a test needs with [on]; every request the
/// app makes is recorded in [requests].
class FakeServer {
  FakeServer() {
    ApiClient.httpClient = MockClient(_handle);
  }

  final requests = <http.Request>[];

  /// The status code sent back for each request, in the same order as [requests].
  final statuses = <int>[];
  final _routes = <String, _Answer>{};

  /// Answers `METHOD /path` (the path without `/api`; the query string is ignored).
  /// Give [json] for a JSON body, [bytes] for a file, or [builder] to decide per request.
  void on(
    String method,
    String path, {
    Object? json,
    int status = 200,
    Uint8List? bytes,
    Object? Function(http.Request request)? builder,
  }) {
    _routes['$method $path'] = _Answer(status: status, json: json, bytes: bytes, builder: builder);
  }

  Future<http.Response> _handle(http.Request request) async {
    requests.add(request);
    final path = request.url.path.replaceFirst('/api', '');
    final answer = _routes['${request.method} $path'];
    if (answer == null) {
      statuses.add(404);
      return http.Response(jsonEncode({'error': 'no fake answer for ${request.method} $path'}), 404);
    }
    statuses.add(answer.status);
    if (answer.bytes != null) {
      return http.Response.bytes(answer.bytes!, answer.status, headers: {'content-type': 'image/png'});
    }
    final body = answer.builder != null ? answer.builder!(request) : answer.json;
    return http.Response(
      body == null ? '' : jsonEncode(body),
      answer.status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  /// The requests made to `METHOD /path`.
  List<http.Request> calls(String method, String path) =>
      requests.where((r) => r.method == method && r.url.path == '/api$path').toList();

  /// The JSON a request carried.
  Map<String, dynamic> jsonOf(http.Request request) => jsonDecode(request.body) as Map<String, dynamic>;
}

class _Answer {
  const _Answer({required this.status, this.json, this.bytes, this.builder});

  final int status;
  final Object? json;
  final Uint8List? bytes;
  final Object? Function(http.Request request)? builder;
}

class _FakeAuthApi implements AuthApi {
  _FakeAuthApi(this.role);

  final String role;

  UserProfile get _user => UserProfile(id: '1', name: 'Test User', email: 'user@example.test', role: role);

  @override
  Future<AuthCredentials> login({required String email, required String password}) async =>
      AuthCredentials(token: 'test-token', user: _user);

  @override
  Future<UserProfile> currentUser(String token) async => _user;
}

class _MemoryTokens implements AuthTokenStorage {
  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> delete() async => _token = null;
}

/// A login API for building an [AuthSession] by hand (it always succeeds as a patient).
AuthApi signedOutApi() => _FakeAuthApi('patient');

/// Token storage that only lives in memory.
AuthTokenStorage memoryTokens() => _MemoryTokens();

/// Makes the app think a user with [role] is signed in.
Future<AuthSession> signInAs(String role) async {
  final session = AuthSession(api: _FakeAuthApi(role), tokenStorage: _MemoryTokens());
  AuthSession.instance = session;
  await session.signIn(email: 'user@example.test', password: 'password');
  return session;
}

/// Makes the app think nobody is signed in.
void signedOut() {
  AuthSession.instance = AuthSession(api: _FakeAuthApi('patient'), tokenStorage: _MemoryTokens());
}

/// Shows [screen] inside the app's real routes and language setup, then waits for it to
/// finish loading.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  Size size = const Size(1100, 2400),
  String language = 'ar',
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await AppLocale.instance.setLanguage(language);
  addTearDown(() => AppLocale.instance.setLanguage('ar'));

  await tester.pumpWidget(
    ListenableBuilder(
      listenable: AppLocale.instance,
      builder: (context, _) => LocaleScope(
        notifier: AppLocale.instance,
        child: MaterialApp(
          locale: AppLocale.instance.locale,
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          onGenerateRoute: AppRouter.onGenerateRoute,
          home: screen,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

// ---- sample server data -------------------------------------------------------------------

Map<String, dynamic> orderJson({
  int id = 7,
  String status = 'pending',
  String fulfillment = 'pickup',
  double total = 30,
  double deliveryFee = 0,
  bool needsPrescription = false,
  List<Map<String, dynamic>> prescriptions = const [],
  Map<String, dynamic>? rating,
  List<String> nextStatuses = const [],
  String? deliveryArea,
  String? deliveryAddress,
}) => {
  'id': id,
  'userId': 1,
  'customerName': 'Test User',
  'pharmacyId': 1,
  'pharmacyName': 'صيدلية الأمل',
  'fulfillment': fulfillment,
  'deliveryAddress': deliveryAddress,
  'deliveryArea': deliveryArea,
  'deliveryFee': deliveryFee,
  'status': status,
  'total': total,
  'notes': null,
  'createdAt': '2026-10-30T10:00:00.000Z',
  'items': [
    {
      'medicineId': 5,
      'name': 'أموكسيسيلين',
      'strength': '500 ملغ',
      'quantity': 2,
      'unitPrice': 15.0,
      'requiresPrescription': needsPrescription,
    },
  ],
  'prescriptions': prescriptions,
  'rating': rating,
  if (nextStatuses.isNotEmpty) 'nextStatuses': nextStatuses,
};

Map<String, dynamic> prescriptionJson({int id = 1, String status = 'pending', String? note}) => {
  'id': id,
  'originalName': 'rx.png',
  'mimeType': 'image/png',
  'status': status,
  'reviewNote': note,
  'createdAt': '2026-10-30T10:05:00.000Z',
};

Map<String, dynamic> pharmacyJson({
  int id = 1,
  bool delivery = true,
  List<Map<String, dynamic>> zones = const [
    {'area': 'رام الله', 'fee': 5.0},
  ],
}) => {
  'id': id,
  'name': 'صيدلية الأمل',
  'area': 'رام الله',
  'address': 'شارع الإرسال',
  'phone': '02-000-0001',
  'latitude': 31.9,
  'longitude': 35.2,
  'deliveryAvailable': delivery,
  'averageRating': 4.5,
  'ratingCount': 2,
  'openNow': true,
  'hours': [
    {'day': 0, 'closed': false, 'opens': '08:30', 'closes': '21:00'},
    {'day': 5, 'closed': true, 'opens': null, 'closes': null},
  ],
  'deliveryZones': zones,
};
