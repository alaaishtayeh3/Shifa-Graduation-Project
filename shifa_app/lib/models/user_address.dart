import 'package:flutter/foundation.dart';

import 'json_helpers.dart';

@immutable
class UserAddress {
  const UserAddress({
    required this.id,
    required this.label,
    required this.city,
    required this.area,
    required this.neighborhood,
    required this.street,
    required this.isDefault,
    this.buildingDetails,
    this.deliveryInstructions,
    this.latitude,
    this.longitude,
  });

  factory UserAddress.fromJson(Map<String, dynamic> json) => UserAddress(
    id: asInt(json['id']),
    label: asString(json['label'], 'other'),
    city: asString(json['city']),
    area: asString(json['area']),
    neighborhood: asString(json['neighborhood']),
    street: asString(json['street']),
    isDefault: json['isDefault'] == true || json['isDefault'] == 1,
    buildingDetails: asStringOrNull(json['buildingDetails']),
    deliveryInstructions: asStringOrNull(json['deliveryInstructions']),
    latitude: json['latitude'] is num
        ? (json['latitude'] as num).toDouble()
        : null,
    longitude: json['longitude'] is num
        ? (json['longitude'] as num).toDouble()
        : null,
  );

  final int id;
  final String label;
  final String city;
  final String area;
  final String neighborhood;
  final String street;
  final String? buildingDetails;
  final String? deliveryInstructions;
  final double? latitude;
  final double? longitude;
  final bool isDefault;

  /// No userId is sent: the server scopes the operation from the JWT.
  Map<String, Object?> toRequestBody() => {
    'label': label,
    'city': city,
    'area': area,
    'neighborhood': neighborhood,
    'street': street,
    'buildingDetails': buildingDetails,
    'deliveryInstructions': deliveryInstructions,
    'isDefault': isDefault,
  };
}
