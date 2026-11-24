import 'dart:typed_data';

import '../models/admin_models.dart';
import '../models/donation_record.dart';
import '../models/json_helpers.dart';
import '../models/medicine.dart';
import '../models/order.dart';
import '../models/pharmacy_profile.dart';
import 'api_client.dart';
import 'api_http.dart';

Map<String, dynamic> _map(dynamic body) => body is Map<String, dynamic>
    ? body
    : throw const ApiException('استجابة الخادم غير صالحة.');

List<Map<String, dynamic>> _list(dynamic body) => body is List
    ? asMapList(body)
    : throw const ApiException('استجابة الخادم غير صالحة.');

/// A date range for reports: `from` and `to` as YYYY-MM-DD (inclusive).
typedef ReportRange = ({String from, String to});

ReportRange lastDays(int days) {
  final to = DateTime.now();
  final from = to.subtract(Duration(days: days - 1));
  return (from: apiDate(from), to: apiDate(to));
}

/// The pharmacy manager's own pharmacy: profile, stock, orders, alerts and reports.
class PharmacyAdminApi {
  PharmacyAdminApi._();

  static const _base = '/pharmacy-admin';

  static Future<PharmacyProfile> profile() async => PharmacyProfile.fromJson(
    _map(await ApiHttp.send('GET', '$_base/pharmacy')),
  );

  static Future<PharmacyProfile> updateProfile(
    Map<String, Object?> changes,
  ) async => PharmacyProfile.fromJson(
    _map(await ApiHttp.send('PUT', '$_base/pharmacy', body: changes)),
  );

  static Future<PharmacyProfile> saveHours(List<OpeningHours> hours) async =>
      PharmacyProfile.fromJson(
        _map(
          await ApiHttp.send(
            'PUT',
            '$_base/hours',
            body: [
              for (final h in hours)
                h.closed
                    ? {'day': h.day, 'closed': true}
                    : {'day': h.day, 'opens': h.opens, 'closes': h.closes},
            ],
          ),
        ),
      );

  static Future<PharmacyProfile> saveZones(List<DeliveryZone> zones) async =>
      PharmacyProfile.fromJson(
        _map(
          await ApiHttp.send(
            'PUT',
            '$_base/delivery-zones',
            body: [
              for (final z in zones) {'area': z.area, 'fee': z.fee},
            ],
          ),
        ),
      );

  // ---- stock
  static Future<List<InventoryItem>> inventory() async =>
      _list(await ApiHttp.send('GET', '$_base/inventory'))
          .map(InventoryItem.fromJson)
          .toList();

  /// Adds a medicine to the stock or updates it. Leave [quantity] / [expiryDate] out to keep
  /// their value; set [clearQuantity] / [clearExpiry] to remove them.
  static Future<void> saveStock(
    int medicineId, {
    required double price,
    required bool available,
    int? quantity,
    bool clearQuantity = false,
    int? lowStockThreshold,
    String? expiryDate,
    bool clearExpiry = false,
  }) => ApiHttp.send(
    'PUT',
    '$_base/inventory/$medicineId',
    body: {
      'price': price,
      'available': available,
      if (clearQuantity) 'quantity': null else 'quantity': ?quantity,
      'lowStockThreshold': ?lowStockThreshold,
      if (clearExpiry) 'expiryDate': null else 'expiryDate': ?expiryDate,
    },
  );

  static Future<void> removeStock(int medicineId) =>
      ApiHttp.send('DELETE', '$_base/inventory/$medicineId');

  /// Adds a new medicine to the shared catalog.
  static Future<Medicine> addToCatalog({
    required String name,
    required String genericName,
    required String strength,
    required String category,
    required bool requiresPrescription,
  }) async => Medicine.fromJson(
    _map(
      await ApiHttp.send(
        'POST',
        '/medicines',
        body: {
          'name': name,
          'genericName': genericName,
          'strength': strength,
          'category': category,
          'requiresPrescription': requiresPrescription,
        },
      ),
    ),
  );

  // ---- orders and prescriptions
  static Future<List<OrderSummary>> orders({String? status}) async => _list(
    await ApiHttp.send('GET', '$_base/orders', query: {'status': status}),
  ).map(OrderSummary.fromJson).toList();

  static Future<OrderDetail> order(int id) async => OrderDetail.fromJson(
    _map(await ApiHttp.send('GET', '$_base/orders/$id')),
  );

  static Future<OrderDetail> setStatus(int id, String status) async =>
      OrderDetail.fromJson(
        _map(
          await ApiHttp.send(
            'PATCH',
            '$_base/orders/$id/status',
            body: {'status': status},
          ),
        ),
      );

  static Future<OrderDetail> reviewPrescription(
    int orderId,
    int prescriptionId, {
    required bool approve,
    String? note,
  }) async => OrderDetail.fromJson(
    _map(
      await ApiHttp.send(
        'POST',
        '$_base/orders/$orderId/prescriptions/$prescriptionId/review',
        body: {'decision': approve ? 'approved' : 'rejected', 'note': ?note},
      ),
    ),
  );

  // ---- alerts and reports
  static Future<PharmacyAlerts> alerts({int days = 30}) async =>
      PharmacyAlerts.fromJson(
        _map(
          await ApiHttp.send('GET', '$_base/alerts', query: {'days': '$days'}),
        ),
      );

  static Future<ReportSummary> summary(ReportRange range) async =>
      ReportSummary.fromJson(
        _map(
          await ApiHttp.send(
            'GET',
            '$_base/reports/summary',
            query: {'from': range.from, 'to': range.to},
          ),
        ),
      );

  static Future<List<SalesDay>> salesByDay(ReportRange range) async => _list(
    await ApiHttp.send(
      'GET',
      '$_base/reports/sales-by-day',
      query: {'from': range.from, 'to': range.to},
    ),
  ).map(SalesDay.fromJson).toList();

  static Future<List<TopMedicine>> topMedicines(
    ReportRange range, {
    int limit = 10,
  }) async => _list(
    await ApiHttp.send(
      'GET',
      '$_base/reports/top-medicines',
      query: {'from': range.from, 'to': range.to, 'limit': '$limit'},
    ),
  ).map(TopMedicine.fromJson).toList();

  /// Downloads the same pharmacy-scoped best-selling report as UTF-8 CSV.
  static Future<Uint8List> topMedicinesCsv(
    ReportRange range, {
    int limit = 10,
  }) {
    final query = Uri(
      queryParameters: {
        'from': range.from,
        'to': range.to,
        'limit': '$limit',
        'format': 'csv',
      },
    ).query;
    return ApiHttp.download('$_base/reports/top-medicines?$query');
  }
}

/// Platform-wide administration.
class PlatformAdminApi {
  PlatformAdminApi._();

  static const _base = '/platform-admin';

  static Future<PlatformStats> stats() async =>
      PlatformStats.fromJson(_map(await ApiHttp.send('GET', '$_base/stats')));

  static Future<List<AdminUser>> users() async =>
      _list(await ApiHttp.send('GET', '$_base/users'))
          .map(AdminUser.fromJson)
          .toList();

  static Future<void> setRole(int userId, String role) =>
      ApiHttp.send('PATCH', '$_base/users/$userId/role', body: {'role': role});

  static Future<List<AdminPharmacy>> pharmacies() async =>
      _list(await ApiHttp.send('GET', '$_base/pharmacies'))
          .map(AdminPharmacy.fromJson)
          .toList();

  static Future<void> createPharmacy({
    required String name,
    required String area,
    required int adminUserId,
  }) => ApiHttp.send(
    'POST',
    '$_base/pharmacies',
    body: {'name': name, 'area': area, 'adminUserId': adminUserId},
  );

  static Future<void> assignAdmin(int pharmacyId, int userId) => ApiHttp.send(
    'PUT',
    '$_base/pharmacies/$pharmacyId/admin',
    body: {'userId': userId},
  );

  static Future<void> removeAdmin(int pharmacyId) =>
      ApiHttp.send('DELETE', '$_base/pharmacies/$pharmacyId/admin');

  static Future<void> deleteRating(int ratingId) =>
      ApiHttp.send('DELETE', '$_base/ratings/$ratingId');

  static Future<ReportSummary> summary(ReportRange range) async =>
      ReportSummary.fromJson(
        _map(
          await ApiHttp.send(
            'GET',
            '$_base/reports/summary',
            query: {'from': range.from, 'to': range.to},
          ),
        ),
      );

  static Future<List<SalesDay>> salesByDay(ReportRange range) async => _list(
    await ApiHttp.send(
      'GET',
      '$_base/reports/sales-by-day',
      query: {'from': range.from, 'to': range.to},
    ),
  ).map(SalesDay.fromJson).toList();

  static Future<List<TopMedicine>> topMedicines(
    ReportRange range, {
    int limit = 10,
  }) async => _list(
    await ApiHttp.send(
      'GET',
      '$_base/reports/top-medicines',
      query: {'from': range.from, 'to': range.to, 'limit': '$limit'},
    ),
  ).map(TopMedicine.fromJson).toList();

  static Future<List<TopPharmacy>> topPharmacies(
    ReportRange range, {
    int limit = 20,
  }) async => _list(
    await ApiHttp.send(
      'GET',
      '$_base/reports/top-pharmacies',
      query: {'from': range.from, 'to': range.to, 'limit': '$limit'},
    ),
  ).map(TopPharmacy.fromJson).toList();
}

/// The donation review queue (pharmacy managers and the system administrator).
class DonationReviewApi {
  DonationReviewApi._();

  static Future<List<DonationRecord>> queue({String? status}) async => _list(
    await ApiHttp.send('GET', '/donation-review', query: {'status': status}),
  ).map(DonationRecord.fromJson).toList();

  static Future<DonationRecord> review(
    int id,
    String status, {
    String? note,
  }) async => DonationRecord.fromJson(
    _map(
      await ApiHttp.send(
        'PATCH',
        '/donation-review/$id',
        body: {'status': status, 'note': ?note},
      ),
    ),
  );
}
