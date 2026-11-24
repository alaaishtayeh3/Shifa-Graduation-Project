import 'dart:typed_data';

import '../models/assistant_answer.dart';
import '../models/donation_record.dart';
import '../models/json_helpers.dart';
import '../models/order.dart';
import '../models/pharmacy_profile.dart';
import '../models/reminder.dart';
import '../models/rewards_summary.dart';
import '../models/user_address.dart';
import 'api_client.dart';
import 'api_http.dart';

Map<String, dynamic> _map(dynamic body) =>
    body is Map<String, dynamic> ? body : throw const ApiException('استجابة الخادم غير صالحة.');

List<Map<String, dynamic>> _list(dynamic body) =>
    body is List ? asMapList(body) : throw const ApiException('استجابة الخادم غير صالحة.');

String _fileType(String filename) =>
    ApiHttp.contentTypeFor(filename) ??
    (throw const ApiException('نوع الملف غير مدعوم. استخدم JPG أو PNG أو PDF.'));

/// Saved addresses for the authenticated account.
class AddressesApi {
  AddressesApi._();

  static Future<List<UserAddress>> list() async =>
      _list(await ApiHttp.send('GET', '/profile/addresses'))
          .map(UserAddress.fromJson)
          .toList();

  static Future<UserAddress> create(Map<String, Object?> fields) async =>
      UserAddress.fromJson(
        _map(await ApiHttp.send('POST', '/profile/addresses', body: fields)),
      );

  static Future<UserAddress> update(
    int addressId,
    Map<String, Object?> fields,
  ) async =>
      UserAddress.fromJson(
        _map(await ApiHttp.send('PATCH', '/profile/addresses/$addressId', body: fields)),
      );

  static Future<void> delete(int addressId) =>
      ApiHttp.send('DELETE', '/profile/addresses/$addressId');
}

/// Orders and prescriptions (patients).
class OrdersApi {
  OrdersApi._();

  static Future<OrderDetail> create({
    required int pharmacyId,
    required String fulfillment,
    required List<({int medicineId, int quantity})> items,
    String? deliveryAddress,
    String? deliveryArea,
    String? notes,
  }) async {
    final body = await ApiHttp.send(
      'POST',
      '/orders',
      body: {
        'pharmacyId': pharmacyId,
        'fulfillment': fulfillment,
        'items': [
          for (final item in items) {'medicineId': item.medicineId, 'quantity': item.quantity},
        ],
        if (deliveryAddress != null && deliveryAddress.isNotEmpty) 'deliveryAddress': deliveryAddress,
        if (deliveryArea != null && deliveryArea.isNotEmpty) 'deliveryArea': deliveryArea,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      },
    );
    return OrderDetail.fromJson(_map(body));
  }

  static Future<List<OrderSummary>> list() async =>
      _list(await ApiHttp.send('GET', '/orders')).map(OrderSummary.fromJson).toList();

  static Future<OrderDetail> get(int id) async =>
      OrderDetail.fromJson(_map(await ApiHttp.send('GET', '/orders/$id')));

  static Future<OrderDetail> cancel(int id) async =>
      OrderDetail.fromJson(_map(await ApiHttp.send('POST', '/orders/$id/cancel')));

  static Future<OrderDetail> uploadPrescription(
    int orderId, {
    required Uint8List bytes,
    required String filename,
  }) async => OrderDetail.fromJson(
    _map(
      await ApiHttp.upload(
        '/orders/$orderId/prescription',
        field: 'file',
        bytes: bytes,
        filename: filename,
        contentType: _fileType(filename),
      ),
    ),
  );

  static Future<Uint8List> prescriptionFile(int prescriptionId) =>
      ApiHttp.download('/prescriptions/$prescriptionId/file');

  static Future<OrderRating> rate(int orderId, {required int stars, String? comment}) async =>
      OrderRating.fromJson(
        _map(
          await ApiHttp.send(
            'PUT',
            '/orders/$orderId/rating',
            body: {'stars': stars, if (comment != null && comment.isNotEmpty) 'comment': comment},
          ),
        ),
      );

  static Future<void> deleteRating(int orderId) =>
      ApiHttp.send('DELETE', '/orders/$orderId/rating');
}

/// Pharmacy details and reviews (no login needed).
class PharmaciesApi {
  PharmaciesApi._();

  static Future<List<PharmacyProfile>> list({String? area, bool deliveryOnly = false}) async =>
      _list(
        await ApiHttp.send(
          'GET',
          '/pharmacies',
          auth: false,
          query: {'area': area, if (deliveryOnly) 'delivery': 'true'},
        ),
      ).map(PharmacyProfile.fromJson).toList();

  static Future<PharmacyProfile> profile(int id) async => PharmacyProfile.fromJson(
    _map(await ApiHttp.send('GET', '/pharmacies/$id', auth: false)),
  );

  /// The medicines this pharmacy sells, with its own prices.
  static Future<List<PharmacyMedicine>> medicines(int id) async =>
      _list(await ApiHttp.send('GET', '/pharmacies/$id/medicines', auth: false))
          .map(PharmacyMedicine.fromJson)
          .toList();

  static Future<PharmacyReviews> reviews(int id, {int limit = 20, int offset = 0}) async =>
      PharmacyReviews.fromJson(
        _map(
          await ApiHttp.send(
            'GET',
            '/pharmacies/$id/ratings',
            auth: false,
            query: {'limit': '$limit', 'offset': '$offset'},
          ),
        ),
      );
}

/// Medication reminders and patient alerts.
class RemindersApi {
  RemindersApi._();

  static Future<List<Reminder>> list({bool activeOnly = false}) async => _list(
    await ApiHttp.send('GET', '/reminders', query: {'active': activeOnly ? 'true' : null}),
  ).map(Reminder.fromJson).toList();

  static Future<Reminder> create({
    int? medicineId,
    String? medicineName,
    String? dosage,
    required List<String> times,
    String? startDate,
    String? endDate,
    int? dosesRemaining,
    String? notes,
  }) async => Reminder.fromJson(
    _map(
      await ApiHttp.send(
        'POST',
        '/reminders',
        body: {
          'medicineId': ?medicineId,
          if (medicineName != null && medicineName.isNotEmpty) 'medicineName': medicineName,
          if (dosage != null && dosage.isNotEmpty) 'dosage': dosage,
          'times': times,
          'startDate': ?startDate,
          'endDate': ?endDate,
          'dosesRemaining': ?dosesRemaining,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        },
      ),
    ),
  );

  /// Changes only the fields in [changes] (see the API guide for names).
  static Future<Reminder> update(int id, Map<String, Object?> changes) async =>
      Reminder.fromJson(_map(await ApiHttp.send('PUT', '/reminders/$id', body: changes)));

  static Future<void> delete(int id) => ApiHttp.send('DELETE', '/reminders/$id');

  static Future<({String date, List<TodayDose> doses})> today({String? date}) async {
    final body = _map(await ApiHttp.send('GET', '/reminders/today', query: {'date': date}));
    return (
      date: asString(body['date']),
      doses: asMapList(body['doses']).map(TodayDose.fromJson).toList(),
    );
  }

  static Future<void> logDose(
    int reminderId, {
    required String time,
    required String status,
    String? date,
  }) => ApiHttp.send(
    'POST',
    '/reminders/$reminderId/doses',
    body: {'time': time, 'status': status, 'date': ?date},
  );

  static Future<List<PatientAlert>> alerts() async =>
      _list(await ApiHttp.send('GET', '/alerts')).map(PatientAlert.fromJson).toList();
}

/// The medicine information assistant (quotes official FDA drug labels).
class AssistantApi {
  AssistantApi._();

  static Future<List<TopicInfo>> topics() async =>
      _list(await ApiHttp.send('GET', '/assistant/topics')).map(TopicInfo.fromJson).toList();

  static Future<AssistantAnswer> ask({int? medicineId, String? name, required String question}) async =>
      AssistantAnswer.fromJson(
        _map(
          await ApiHttp.send(
            'POST',
            '/assistant/ask',
            body: {
              'medicineId': ?medicineId,
              if (medicineId == null && name != null) 'name': name,
              'question': question,
            },
          ),
        ),
      );

  /// One topic (or the whole label when [topic] is null) of any medicine, by name.
  static Future<AssistantAnswer> search(String name, {String? topic}) async =>
      AssistantAnswer.fromJson(
        _map(await ApiHttp.send('GET', '/assistant/search', query: {'name': name, 'topic': topic})),
      );

  /// One topic (or the whole label when [topic] is null) of a catalog medicine.
  static Future<AssistantAnswer> medicineInfo(int medicineId, {String? topic}) async =>
      AssistantAnswer.fromJson(
        _map(await ApiHttp.send('GET', '/assistant/medicines/$medicineId', query: {'topic': topic})),
      );
}

/// Donations (patients).
class DonationsApi {
  DonationsApi._();

  static Future<List<DonationRecord>> list() async =>
      _list(await ApiHttp.send('GET', '/donations')).map(DonationRecord.fromJson).toList();

  static Future<DonationRecord> create({
    required String medicineName,
    required String strength,
    required String form,
    required String quantity,
    required String expiryDate,
    required String approximateArea,
    String? storageConditions,
    String? notes,
    Uint8List? photoBytes,
    String? photoName,
  }) async {
    final fields = {
      'medicineName': medicineName,
      'strength': strength,
      'form': form,
      'quantity': quantity,
      'expiryDate': expiryDate,
      'approximateArea': approximateArea,
      if (storageConditions != null && storageConditions.isNotEmpty) 'storageConditions': storageConditions,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    };
    final body = photoBytes == null
        ? await ApiHttp.send('POST', '/donations', body: fields)
        : await ApiHttp.upload(
            '/donations',
            fields: fields,
            field: 'photo',
            bytes: photoBytes,
            filename: photoName ?? 'photo.jpg',
            contentType: _fileType(photoName ?? 'photo.jpg'),
          );
    return DonationRecord.fromJson(_map(body));
  }

  static Future<void> withdraw(int id) => ApiHttp.send('DELETE', '/donations/$id');

  static Future<Uint8List> photo(int id) => ApiHttp.download('/donations/$id/photo');
}

/// Reward points.
class RewardsApi {
  RewardsApi._();

  static Future<RewardsSummary> summary() async =>
      RewardsSummary.fromJson(_map(await ApiHttp.send('GET', '/rewards')));
}
