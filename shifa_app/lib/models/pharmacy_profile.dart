import 'json_helpers.dart';
import 'medicine.dart';

class OpeningHours {
  const OpeningHours({required this.day, required this.closed, this.opens, this.closes});

  factory OpeningHours.fromJson(Map<String, dynamic> json) => OpeningHours(
    day: asInt(json['day']),
    closed: json['closed'] == true,
    opens: asStringOrNull(json['opens']),
    closes: asStringOrNull(json['closes']),
  );

  /// 0 = Sunday ... 6 = Saturday.
  final int day;
  final bool closed;
  final String? opens;
  final String? closes;
}

class DeliveryZone {
  const DeliveryZone({required this.area, required this.fee});

  factory DeliveryZone.fromJson(Map<String, dynamic> json) =>
      DeliveryZone(area: asString(json['area']), fee: asDouble(json['fee']));

  final String area;
  final double fee;
}

/// A pharmacy as the public API describes it.
class PharmacyProfile {
  const PharmacyProfile({
    required this.id,
    required this.name,
    required this.area,
    this.address,
    this.phone,
    this.latitude,
    this.longitude,
    this.deliveryAvailable = false,
    this.averageRating,
    this.ratingCount = 0,
    this.openNow,
    this.hours = const [],
    this.deliveryZones = const [],
    this.services = const [],
    this.suspended = false,
  });

  factory PharmacyProfile.fromJson(Map<String, dynamic> json) => PharmacyProfile(
    id: asInt(json['id']),
    name: asString(json['name']),
    area: asString(json['area']),
    address: asStringOrNull(json['address']),
    phone: asStringOrNull(json['phone']),
    latitude: json['latitude'] is num ? (json['latitude'] as num).toDouble() : null,
    longitude: json['longitude'] is num ? (json['longitude'] as num).toDouble() : null,
    deliveryAvailable: json['deliveryAvailable'] == true,
    averageRating: json['averageRating'] is num ? (json['averageRating'] as num).toDouble() : null,
    ratingCount: asInt(json['ratingCount']),
    openNow: json['openNow'] is bool ? json['openNow'] as bool : null,
    hours: asMapList(json['hours']).map(OpeningHours.fromJson).toList(),
    deliveryZones: asMapList(json['deliveryZones']).map(DeliveryZone.fromJson).toList(),
    services: json['services'] is List ? (json['services'] as List).whereType<String>().toList() : const [],
    suspended: json['suspended'] == true,
  );

  final int id;
  final String name;
  final String area;
  final String? address;
  final String? phone;
  final double? latitude;
  final double? longitude;
  final bool deliveryAvailable;
  final double? averageRating;
  final int ratingCount;

  /// Null when the pharmacy has not published its opening hours.
  final bool? openNow;
  final List<OpeningHours> hours;
  final List<DeliveryZone> deliveryZones;

  /// Extra services such as `blood_pressure`.
  final List<String> services;

  /// True only in the manager's own profile: patients never see such a pharmacy.
  final bool suspended;
}

class PharmacyReview {
  const PharmacyReview({
    required this.id,
    required this.stars,
    this.comment,
    this.createdAt,
    required this.reviewer,
  });

  factory PharmacyReview.fromJson(Map<String, dynamic> json) => PharmacyReview(
    id: asInt(json['id']),
    stars: asInt(json['stars']),
    comment: asStringOrNull(json['comment']),
    createdAt: asDateTime(json['createdAt']),
    reviewer: asString(json['reviewer']),
  );

  final int id;
  final int stars;
  final String? comment;
  final DateTime? createdAt;
  final String reviewer;
}

class PharmacyReviews {
  const PharmacyReviews({
    required this.average,
    required this.count,
    required this.breakdown,
    required this.reviews,
  });

  factory PharmacyReviews.fromJson(Map<String, dynamic> json) {
    final raw = json['breakdown'];
    return PharmacyReviews(
      average: json['average'] is num ? (json['average'] as num).toDouble() : null,
      count: asInt(json['count']),
      breakdown: {
        for (var stars = 1; stars <= 5; stars++)
          stars: raw is Map ? asInt(raw['$stars']) : 0,
      },
      reviews: asMapList(json['ratings']).map(PharmacyReview.fromJson).toList(),
    );
  }

  final double? average;
  final int count;

  /// How many ratings of each star (1 to 5).
  final Map<int, int> breakdown;
  final List<PharmacyReview> reviews;
}

/// One medicine on a pharmacy's own shelf, with that pharmacy's price.
class PharmacyMedicine {
  const PharmacyMedicine({required this.medicine, required this.price, required this.available});

  /// A row of `GET /pharmacies/:id/medicines`: the catalog fields plus `price` and `available`.
  factory PharmacyMedicine.fromJson(Map<String, dynamic> json) => PharmacyMedicine(
    medicine: Medicine.fromJson(json),
    price: asDouble(json['price']),
    available: json['available'] == true,
  );

  final Medicine medicine;
  final double price;
  final bool available;

  /// The same thing in the form the cart takes.
  PharmacyOffer offerFrom(PharmacyProfile pharmacy) => PharmacyOffer(
    pharmacyId: pharmacy.id,
    pharmacyName: pharmacy.name,
    area: pharmacy.area,
    price: price,
    available: available,
  );
}
