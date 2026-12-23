import 'dart:typed_data';

import '../models/assistant_answer.dart';
import '../models/donation_record.dart';
import '../models/forum.dart';
import '../models/health_reading.dart';
import '../models/health_report.dart';
import '../models/herb_check.dart';
import '../models/home_medicine.dart';
import '../models/json_helpers.dart';
import '../models/medicine.dart';
import '../models/order.dart';
import '../models/pharmacy_profile.dart';
import '../models/reminder.dart';
import '../models/vaccination.dart';
import '../models/rewards_summary.dart';
import '../models/user_address.dart';
import 'api_client.dart';
import 'api_http.dart';
import 'auth_session.dart';
import '../models/health_chat.dart';
import '../models/meal_analysis.dart';
import '../models/prescription_reading.dart';
import '../models/road_checkpoint.dart';

Map<String, dynamic> _map(dynamic body) => body is Map<String, dynamic>
    ? body
    : throw const ApiException('استجابة الخادم غير صالحة.');

List<Map<String, dynamic>> _list(dynamic body) => body is List
    ? asMapList(body)
    : throw const ApiException('استجابة الخادم غير صالحة.');

String _fileType(String filename) =>
    ApiHttp.contentTypeFor(filename) ??
    (throw const ApiException(
      'نوع الملف غير مدعوم. استخدم JPG أو PNG أو PDF.',
    ));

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
  ) async => UserAddress.fromJson(
    _map(
      await ApiHttp.send(
        'PATCH',
        '/profile/addresses/$addressId',
        body: fields,
      ),
    ),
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
          for (final item in items)
            {'medicineId': item.medicineId, 'quantity': item.quantity},
        ],
        if (deliveryAddress != null && deliveryAddress.isNotEmpty)
          'deliveryAddress': deliveryAddress,
        if (deliveryArea != null && deliveryArea.isNotEmpty)
          'deliveryArea': deliveryArea,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      },
    );
    return OrderDetail.fromJson(_map(body));
  }

  static Future<List<OrderSummary>> list() async =>
      _list(await ApiHttp.send('GET', '/orders'))
          .map(OrderSummary.fromJson)
          .toList();

  static Future<OrderDetail> get(int id) async =>
      OrderDetail.fromJson(_map(await ApiHttp.send('GET', '/orders/$id')));

  static Future<OrderDetail> cancel(int id) async => OrderDetail.fromJson(
    _map(await ApiHttp.send('POST', '/orders/$id/cancel')),
  );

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

  static Future<OrderRating> rate(
    int orderId, {
    required int stars,
    String? comment,
  }) async => OrderRating.fromJson(
    _map(
      await ApiHttp.send(
        'PUT',
        '/orders/$orderId/rating',
        body: {
          'stars': stars,
          if (comment != null && comment.isNotEmpty) 'comment': comment,
        },
      ),
    ),
  );

  static Future<void> deleteRating(int orderId) =>
      ApiHttp.send('DELETE', '/orders/$orderId/rating');
}

/// Pharmacy details and reviews (no login needed).
class PharmaciesApi {
  PharmaciesApi._();

  static Future<List<PharmacyProfile>> list({
    String? area,
    bool deliveryOnly = false,
  }) async => _list(
    await ApiHttp.send(
      'GET',
      '/pharmacies',
      auth: false,
      query: {'area': area, if (deliveryOnly) 'delivery': 'true'},
    ),
  ).map(PharmacyProfile.fromJson).toList();

  static Future<PharmacyProfile> profile(int id) async =>
      PharmacyProfile.fromJson(
        _map(await ApiHttp.send('GET', '/pharmacies/$id', auth: false)),
      );

  /// The medicines this pharmacy sells, with its own prices.
  static Future<List<PharmacyMedicine>> medicines(int id) async =>
      _list(await ApiHttp.send('GET', '/pharmacies/$id/medicines', auth: false))
          .map(PharmacyMedicine.fromJson)
          .toList();

  static Future<PharmacyReviews> reviews(
    int id, {
    int limit = 20,
    int offset = 0,
  }) async => PharmacyReviews.fromJson(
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
    await ApiHttp.send(
      'GET',
      '/reminders',
      query: {'active': activeOnly ? 'true' : null},
    ),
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
          if (medicineName != null && medicineName.isNotEmpty)
            'medicineName': medicineName,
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
      Reminder.fromJson(
        _map(await ApiHttp.send('PUT', '/reminders/$id', body: changes)),
      );

  static Future<void> delete(int id) =>
      ApiHttp.send('DELETE', '/reminders/$id');

  static Future<({String date, List<TodayDose> doses})> today({
    String? date,
  }) async {
    final body = _map(
      await ApiHttp.send('GET', '/reminders/today', query: {'date': date}),
    );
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
      _list(await ApiHttp.send('GET', '/alerts'))
          .map(PatientAlert.fromJson)
          .toList();
}

/// The medicine information assistant (quotes official FDA drug labels).
class AssistantApi {
  AssistantApi._();

  static Future<List<HerbInfo>> herbs() async =>
      _list(await ApiHttp.send('GET', '/assistant/herbs'))
          .map(HerbInfo.fromJson)
          .toList();

  /// What the official label of a medicine says about [herbs] (their ids).
  static Future<HerbCheck> checkHerbs({
    int? medicineId,
    String? name,
    required List<String> herbs,
    bool explain = false,
    required String language,
  }) async => HerbCheck.fromJson(
    _map(
      await ApiHttp.send(
        'POST',
        '/assistant/herbs',
        body: {
          'medicineId': ?medicineId,
          if (medicineId == null && name != null) 'name': name,
          'herbs': herbs,
          'explain': explain,
          'language': language,
        },
      ),
    ),
  );

  static Future<List<TopicInfo>> topics() async =>
      _list(await ApiHttp.send('GET', '/assistant/topics'))
          .map(TopicInfo.fromJson)
          .toList();

  static Future<AssistantAnswer> ask({
    int? medicineId,
    String? name,
    required String question,
  }) async => AssistantAnswer.fromJson(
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
        _map(
          await ApiHttp.send(
            'GET',
            '/assistant/search',
            query: {'name': name, 'topic': topic},
          ),
        ),
      );

  /// One topic (or the whole label when [topic] is null) of a catalog medicine.
  static Future<AssistantAnswer> medicineInfo(
    int medicineId, {
    String? topic,
  }) async => AssistantAnswer.fromJson(
    _map(
      await ApiHttp.send(
        'GET',
        '/assistant/medicines/$medicineId',
        query: {'topic': topic},
      ),
    ),
  );
}

/// Donations (patients).
class DonationsApi {
  DonationsApi._();

  static Future<List<DonationRecord>> list() async =>
      _list(await ApiHttp.send('GET', '/donations'))
          .map(DonationRecord.fromJson)
          .toList();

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
      if (storageConditions != null && storageConditions.isNotEmpty)
        'storageConditions': storageConditions,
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

  static Future<void> withdraw(int id) =>
      ApiHttp.send('DELETE', '/donations/$id');

  static Future<Uint8List> photo(int id) =>
      ApiHttp.download('/donations/$id/photo');
}

/// Reward points.
class RewardsApi {
  RewardsApi._();

  static Future<RewardsSummary> summary() async =>
      RewardsSummary.fromJson(_map(await ApiHttp.send('GET', '/rewards')));
}

/// Children and their vaccination schedule.
class ChildrenApi {
  ChildrenApi._();

  static Future<List<Child>> list() async =>
      _list(await ApiHttp.send('GET', '/children'))
          .map(Child.fromJson)
          .toList();

  static Future<Child> create({
    required String name,
    required String birthDate,
    String? sex,
  }) async => Child.fromJson(
    _map(
      await ApiHttp.send(
        'POST',
        '/children',
        body: {'name': name, 'birthDate': birthDate, 'sex': ?sex},
      ),
    ),
  );

  static Future<void> delete(int id) => ApiHttp.send('DELETE', '/children/$id');

  /// The vaccine assistant for one child: same chat as the health assistant, but the server
  /// tells the model the child's age and vaccination schedule.
  static Future<HealthChatReply> ask(
    int id,
    List<ChatTurn> turns, {
    required String language,
  }) async => HealthChatReply.fromJson(
    _map(
      await ApiHttp.send(
        'POST',
        '/children/$id/assistant',
        timeout: const Duration(seconds: 75),
        body: {
          'messages': [
            for (final turn in turns)
              {
                'role': turn.fromUser ? 'user' : 'assistant',
                'content': turn.text,
              },
          ],
          'language': language,
        },
      ),
    ),
  );

  static Future<VaccinationPlan> plan(int id) async => VaccinationPlan.fromJson(
    _map(await ApiHttp.send('GET', '/children/$id/vaccinations')),
  );

  static Future<void> markGiven(
    int id,
    String code, {
    required String givenOn,
    String? note,
  }) => ApiHttp.send(
    'PUT',
    '/children/$id/vaccinations/$code',
    body: {
      'givenOn': givenOn,
      if (note != null && note.isNotEmpty) 'note': note,
    },
  );

  static Future<void> unmark(int id, String code) =>
      ApiHttp.send('DELETE', '/children/$id/vaccinations/$code');
}

/// Other products that can stand in for a medicine.
class AlternativesApi {
  AlternativesApi._();

  /// [sameIngredient] share the active ingredient; [sameCategory] only the category, so
  /// they are never a like-for-like swap.
  static Future<
    ({
      List<MedicineAlternative> sameIngredient,
      List<MedicineAlternative> sameCategory,
    })
  >
  forMedicine(String id) async {
    final body = _map(
      await ApiHttp.send('GET', '/medicines/$id/alternatives', auth: false),
    );
    List<MedicineAlternative> read(Object? key) =>
        asMapList(body[key]).map(MedicineAlternative.fromJson).toList();
    return (
      sameIngredient: read('sameIngredient'),
      sameCategory: read('sameCategory'),
    );
  }
}

/// The health forum. Reading is open to visitors; a signed-in reader also gets
/// their own likes back, so the token is sent whenever there is one.
class ForumApi {
  ForumApi._();

  static bool get _signedIn => AuthSession.instance.token != null;

  static Future<ForumPage> feed({String? category, int? before}) async =>
      ForumPage.fromJson(
        _map(
          await ApiHttp.send(
            'GET',
            '/forum/posts',
            query: {'category': category, 'before': before?.toString()},
            auth: _signedIn,
          ),
        ),
      );

  static Future<ForumPost> post(int id) async => ForumPost.fromJson(
    _map(await ApiHttp.send('GET', '/forum/posts/$id', auth: _signedIn)),
  );

  static Future<List<ForumPost>> mine() async =>
      _list(await ApiHttp.send('GET', '/forum/my-posts'))
          .map(ForumPost.fromJson)
          .toList();

  /// Returns the status the post got: pending for patients, published for staff.
  static Future<String> create({
    required String title,
    required String body,
    required String category,
    String? videoUrl,
  }) async {
    final result = _map(
      await ApiHttp.send(
        'POST',
        '/forum/posts',
        body: {
          'title': title,
          'body': body,
          'category': category,
          if (videoUrl != null && videoUrl.isNotEmpty) 'videoUrl': videoUrl,
        },
      ),
    );
    return asString(result['status'], 'pending');
  }

  static Future<void> delete(int id) =>
      ApiHttp.send('DELETE', '/forum/posts/$id');

  /// Likes or un-likes; returns the new state and count.
  static Future<(bool liked, int count)> toggleLike(int id) async {
    final result = _map(await ApiHttp.send('POST', '/forum/posts/$id/like'));
    return (result['liked'] == true, asInt(result['likeCount']));
  }

  static Future<List<ForumComment>> comments(int id) async =>
      _list(await ApiHttp.send('GET', '/forum/posts/$id/comments', auth: false))
          .map(ForumComment.fromJson)
          .toList();

  static Future<void> addComment(int id, String body) =>
      ApiHttp.send('POST', '/forum/posts/$id/comments', body: {'body': body});

  static Future<void> deleteComment(int id) =>
      ApiHttp.send('DELETE', '/forum/comments/$id');

  static Future<void> report({
    required bool comment,
    required int id,
    required String reason,
  }) => ApiHttp.send(
    'POST',
    comment ? '/forum/comments/$id/report' : '/forum/posts/$id/report',
    body: {'reason': reason},
  );

  // Moderation (system administrators).
  static Future<List<ForumPost>> pending() async =>
      _list(await ApiHttp.send('GET', '/forum/admin/pending'))
          .map(ForumPost.fromJson)
          .toList();

  static Future<void> approve(int id) =>
      ApiHttp.send('POST', '/forum/admin/posts/$id/approve');

  /// A suggested decision for a pending post (rule checks, and the AI when set up).
  static Future<ModerationSuggestion> suggest(int id, String language) async =>
      ModerationSuggestion.fromJson(
        _map(
          await ApiHttp.send(
            'POST',
            '/forum/admin/posts/$id/suggest',
            body: {'language': language},
          ),
        ),
      );

  static Future<void> reject(int id, String note) => ApiHttp.send(
    'POST',
    '/forum/admin/posts/$id/reject',
    body: {'note': note},
  );

  static Future<List<ForumReport>> reports() async =>
      _list(await ApiHttp.send('GET', '/forum/admin/reports'))
          .map(ForumReport.fromJson)
          .toList();

  static Future<void> resolveReport(int id) =>
      ApiHttp.send('POST', '/forum/admin/reports/$id/resolve');
}

/// The medicines a person keeps at home, with their expiry dates.
/// Blood sugar, blood pressure, weight and pulse taken at home.
class HealthReadingsApi {
  HealthReadingsApi._();

  static Future<HealthReadings> list({
    ReadingKind? kind,
    int days = 90,
  }) async => HealthReadings.fromJson(
    _map(
      await ApiHttp.send(
        'GET',
        '/health-readings?days=$days${kind == null ? '' : '&kind=${kind.code}'}',
      ),
    ),
  );

  static Future<HealthReading> add({
    required ReadingKind kind,
    required double value,
    double? value2,
    GlucoseContext? context,
    String? note,
    String? measuredAt,
  }) async => HealthReading.fromJson(
    _map(
      await ApiHttp.send(
        'POST',
        '/health-readings',
        body: {
          'kind': kind.code,
          'value': value,
          'value2': ?value2,
          'context': ?context?.code,
          'note': ?note,
          'measuredAt': ?measuredAt,
        },
      ),
    ),
  );

  static Future<void> delete(int id) =>
      ApiHttp.send('DELETE', '/health-readings/$id');
}

/// A month of the patient's health, and its written summary.
class HealthReportApi {
  HealthReportApi._();

  /// [month] is YYYY-MM; null means this month.
  static Future<HealthReport> get([String? month]) async =>
      HealthReport.fromJson(
        _map(
          await ApiHttp.send(
            'GET',
            '/health-report${month == null ? '' : '?month=$month'}',
          ),
        ),
      );

  static Future<ReportSummary> summary({
    required String month,
    required String language,
  }) async => ReportSummary.fromJson(
    _map(
      await ApiHttp.send(
        'POST',
        '/health-report/summary',
        body: {'month': month, 'language': language},
      ),
    ),
  );
}

class HomeMedicinesApi {
  HomeMedicinesApi._();

  static Future<HomeMedicineBox> list() async => HomeMedicineBox.fromJson(
    _map(await ApiHttp.send('GET', '/home-medicines')),
  );

  static Map<String, Object?> _body({
    required String name,
    required String expiryDate,
    String? strength,
    String? quantity,
    String? notes,
  }) => {
    'name': name,
    'expiryDate': expiryDate,
    'strength': strength,
    'quantity': quantity,
    'notes': notes,
  };

  static Future<HomeMedicine> create({
    required String name,
    required String expiryDate,
    String? strength,
    String? quantity,
    String? notes,
  }) async => HomeMedicine.fromJson(
    _map(
      await ApiHttp.send(
        'POST',
        '/home-medicines',
        body: _body(
          name: name,
          expiryDate: expiryDate,
          strength: strength,
          quantity: quantity,
          notes: notes,
        ),
      ),
    ),
  );

  static Future<HomeMedicine> update(
    int id, {
    required String name,
    required String expiryDate,
    String? strength,
    String? quantity,
    String? notes,
  }) async => HomeMedicine.fromJson(
    _map(
      await ApiHttp.send(
        'PUT',
        '/home-medicines/$id',
        body: _body(
          name: name,
          expiryDate: expiryDate,
          strength: strength,
          quantity: quantity,
          notes: notes,
        ),
      ),
    ),
  );

  static Future<void> delete(int id) =>
      ApiHttp.send('DELETE', '/home-medicines/$id');
}

/// Checkpoint updates, read through our server (it holds the source's key).
class RoadsApi {
  RoadsApi._();

  static Future<CheckpointBoard> checkpoints() async =>
      CheckpointBoard.fromJson(
        _map(await ApiHttp.send('GET', '/roads/checkpoints', auth: false)),
      );
}

/// The health assistant chat.
class HealthAssistantApi {
  HealthAssistantApi._();

  static Future<HealthAssistantStatus> status() async =>
      HealthAssistantStatus.fromJson(
        _map(await ApiHttp.send('GET', '/health-assistant/status')),
      );

  /// Sends the conversation (the server keeps the last 12 messages) and returns the reply.
  static Future<HealthChatReply> chat(
    List<ChatTurn> turns, {
    required String language,
  }) async => HealthChatReply.fromJson(
    _map(
      await ApiHttp.send(
        'POST',
        '/health-assistant/chat',
        // A model that thinks before answering can take longer than a normal request.
        timeout: const Duration(seconds: 75),
        body: {
          'messages': [
            for (final turn in turns)
              {
                'role': turn.fromUser ? 'user' : 'assistant',
                'content': turn.text,
              },
          ],
          'language': language,
        },
      ),
    ),
  );
}

/// The meal assistant: one photo in, an estimate out.
class MealAssistantApi {
  MealAssistantApi._();

  static Future<MealReply> analyse({
    required Uint8List bytes,
    required String filename,
    required String contentType,
    required List<String> conditions,
    required String note,
    required String language,
  }) async => MealReply.fromJson(
    _map(
      await ApiHttp.upload(
        '/health-assistant/meal',
        field: 'photo',
        bytes: bytes,
        filename: filename,
        contentType: contentType,
        fields: {
          'language': language,
          if (conditions.isNotEmpty) 'conditions': conditions.join(','),
          if (note.trim().isNotEmpty) 'note': note.trim(),
        },
        // Reading a photo with a thinking model can take a while.
        timeout: const Duration(seconds: 90),
      ),
    ),
  );
}

/// Reading a prescription: the medicines on it, matched to the catalogue.
class PrescriptionReaderApi {
  PrescriptionReaderApi._();

  static Future<PrescriptionReply> read({
    required Uint8List bytes,
    required String filename,
    required String contentType,
    required String language,
  }) async => PrescriptionReply.fromJson(
    _map(
      await ApiHttp.upload(
        '/health-assistant/prescription',
        field: 'photo',
        bytes: bytes,
        filename: filename,
        contentType: contentType,
        fields: {'language': language},
        timeout: const Duration(seconds: 90),
      ),
    ),
  );
}

/// "Tell me when it is available".
class WatchesApi {
  WatchesApi._();

  static Future<List<MedicineWatch>> list() async =>
      _list(await ApiHttp.send('GET', '/watches'))
          .map(MedicineWatch.fromJson)
          .toList();

  static Future<bool> isWatching(String medicineId) async =>
      _map(await ApiHttp.send('GET', '/watches/$medicineId'))['watching'] ==
      true;

  static Future<void> watch(String medicineId) =>
      ApiHttp.send('PUT', '/watches/$medicineId');

  static Future<void> unwatch(String medicineId) =>
      ApiHttp.send('DELETE', '/watches/$medicineId');
}
