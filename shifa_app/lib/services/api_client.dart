import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/medicine.dart';

class ApiException implements Exception {
  const ApiException(this.message);
  final String message;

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

  static const _override = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_override.isNotEmpty) return _override;
    // The Android emulator reaches the host machine at 10.0.2.2.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000/api';
    }
    return 'http://localhost:3000/api';
  }

  static const _timeout = Duration(seconds: 10);

  static Future<List<Medicine>> fetchMedicines([String search = '']) async {
    final rows = await _getList('/medicines', {'search': search});
    return rows.map(Medicine.fromJson).toList();
  }

  static Future<List<PharmacyOffer>> fetchOffers(String medicineId) async {
    final rows = await _getList('/medicines/$medicineId/offers');
    return rows.map(PharmacyOffer.fromJson).toList();
  }

  static Future<List<PharmacyOffer>> fetchPharmacies() async {
    final rows = await _getList('/pharmacies');
    return rows.map(PharmacyOffer.fromJson).toList();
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
      final response = await http.get(uri).timeout(_timeout);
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
