import '../models/json_helpers.dart';
import '../models/platform_models.dart';
import 'api_client.dart';
import 'api_http.dart';

List<Map<String, dynamic>> _list(dynamic body) => body is List
    ? asMapList(body)
    : throw const ApiException('استجابة الخادم غير صالحة.');

Map<String, dynamic> _map(dynamic body) => body is Map<String, dynamic>
    ? body
    : throw const ApiException('استجابة الخادم غير صالحة.');

/// What the platform offers to patients and everyone else: rules, videos,
/// announcements, products, complaints and pharmacy applications.
class PlatformApi {
  PlatformApi._();

  static Future<PlatformRules> rules() async => PlatformRules.fromJson(
    _map(await ApiHttp.send('GET', '/platform', auth: false)),
  );

  static Future<List<GuideVideo>> videos() async => _list(
    await ApiHttp.send('GET', '/videos', auth: false),
  ).map(GuideVideo.fromJson).toList();

  /// The announcements meant for the signed-in account.
  static Future<List<Announcement>> announcements() async => _list(
    await ApiHttp.send('GET', '/announcements'),
  ).map(Announcement.fromJson).toList();

  static Future<List<Product>> products({
    String? search,
    String? category,
    int? pharmacyId,
  }) async => _list(
    await ApiHttp.send(
      'GET',
      '/products',
      auth: false,
      query: {
        'search': search,
        'category': category,
        'pharmacyId': pharmacyId?.toString(),
      },
    ),
  ).map(Product.fromJson).toList();

  static Future<List<Complaint>> myComplaints() async => _list(
    await ApiHttp.send('GET', '/complaints'),
  ).map(Complaint.fromJson).toList();

  static Future<void> sendComplaint({
    required String subject,
    required String body,
    int? orderId,
  }) => ApiHttp.send(
    'POST',
    '/complaints',
    body: {'subject': subject, 'body': body, 'orderId': ?orderId},
  );

  static Future<List<PharmacyApplication>> myApplications() async => _list(
    await ApiHttp.send('GET', '/pharmacy-applications'),
  ).map(PharmacyApplication.fromJson).toList();

  static Future<void> apply(Map<String, String> fields) =>
      ApiHttp.send('POST', '/pharmacy-applications', body: fields);
}
