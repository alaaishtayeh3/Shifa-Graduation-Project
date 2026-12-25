import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'api_client.dart';
import 'auth_session.dart';

/// Low-level requests for the endpoints that need a logged-in user (orders, reminders,
/// donations, admin screens...). The login token is added automatically.
///
/// Tests can replace [client] with a fake `MockClient`.
class ApiHttp {
  ApiHttp._();

  static http.Client get client => ApiClient.httpClient;
  static set client(http.Client value) => ApiClient.httpClient = value;
  static const _timeout = Duration(seconds: 20);

  static Uri _uri(String path, [Map<String, String?>? query]) {
    final clean = <String, String>{
      for (final entry in (query ?? const <String, String?>{}).entries)
        if (entry.value != null && entry.value!.isNotEmpty) entry.key: entry.value!,
    };
    return Uri.parse('${ApiClient.baseUrl}$path').replace(
      queryParameters: clean.isEmpty ? null : clean,
    );
  }

  static Map<String, String> _headers({required bool auth, bool json = false}) {
    final headers = <String, String>{};
    if (json) headers['Content-Type'] = 'application/json';
    if (auth) {
      final token = AuthSession.instance.token;
      if (token == null) {
        throw const ApiException('سجّل الدخول أولًا للمتابعة.', statusCode: 401);
      }
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  /// Sends a JSON request and returns the decoded JSON (a Map or a List), or null when the
  /// server answers with no body (204). Throws [ApiException] for errors.
  static Future<dynamic> send(
    String method,
    String path, {
    Map<String, String?>? query,
    Object? body,
    bool auth = true,
    Duration? timeout,
  }) async {
    final request = http.Request(method, _uri(path, query));
    request.headers.addAll(_headers(auth: auth, json: body != null));
    if (body != null) request.body = jsonEncode(body);
    final response = await _run(request, timeout: timeout);
    return _decode(response);
  }

  /// Sends a file (multipart form). [contentType] must be the real type, for example
  /// `image/png`, because the server checks it.
  static Future<dynamic> upload(
    String path, {
    Map<String, String> fields = const {},
    required String field,
    required Uint8List bytes,
    required String filename,
    required String contentType,
    Duration? timeout,
  }) async {
    final request = http.MultipartRequest('POST', _uri(path));
    request.headers.addAll(_headers(auth: true));
    request.fields.addAll(fields);
    request.files.add(
      http.MultipartFile.fromBytes(
        field,
        bytes,
        filename: filename,
        contentType: MediaType.parse(contentType),
      ),
    );
    final response = await _run(request, timeout: timeout);
    return _decode(response);
  }

  /// Downloads a file (for example a prescription image) as bytes.
  static Future<Uint8List> download(String path) async {
    final request = http.Request('GET', _uri(path));
    request.headers.addAll(_headers(auth: true));
    final response = await _run(request);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(_message(response.statusCode, null), statusCode: response.statusCode);
    }
    return response.bodyBytes;
  }

  /// The `Content-Type` for a picked file, or null if it is not an allowed type.
  static String? contentTypeFor(String filename) {
    final dot = filename.lastIndexOf('.');
    final ext = dot < 0 ? '' : filename.substring(dot + 1).toLowerCase();
    return switch (ext) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'pdf' => 'application/pdf',
      _ => null,
    };
  }

  /// [timeout] overrides the usual 20 seconds, for the few calls that are slow by nature.
  static Future<http.Response> _run(http.BaseRequest request, {Duration? timeout}) async {
    try {
      final limit = ApiClient.timeoutFor(timeout ?? _timeout);
      final response = await http.Response.fromStream(await client.send(request).timeout(limit))
          .timeout(limit);
      ApiClient.markServerAnswered();
      return response;
    } on TimeoutException {
      throw const ApiException('انتهت مهلة الاتصال بالخادم.');
    } catch (_) {
      throw const ApiException('تعذّر الاتصال بالخادم. تأكد من تشغيله ثم حاول مرة أخرى.');
    }
  }

  static dynamic _decode(http.Response response) {
    dynamic body;
    if (response.bodyBytes.isNotEmpty) {
      try {
        body = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        body = null;
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = body is Map<String, dynamic> && body['error'] is String
          ? body['error'] as String
          : null;
      throw ApiException(_message(response.statusCode, detail), statusCode: response.statusCode);
    }
    return body;
  }

  /// An Arabic explanation for the status code. For errors where the server explains what
  /// was wrong (for example "Only 3 of X left"), its English sentence is added on a new line.
  static String _message(int status, String? detail) {
    final base = switch (status) {
      400 => 'تعذّر تنفيذ الطلب. راجع البيانات المدخلة.',
      401 => 'انتهت الجلسة أو لم تسجّل الدخول.',
      403 => 'لا تملك صلاحية لهذا الإجراء.',
      404 => 'العنصر المطلوب غير موجود.',
      409 => 'لا يمكن تنفيذ هذا الإجراء في الحالة الحالية.',
      429 => 'محاولات كثيرة. انتظر قليلًا ثم أعد المحاولة.',
      503 => 'الخدمة الخارجية غير متاحة حاليًا.',
      _ => 'خطأ من الخادم ($status).',
    };
    final explain = const {400, 404, 409, 503}.contains(status) && detail != null;
    return explain ? '$base\n$detail' : base;
  }
}
