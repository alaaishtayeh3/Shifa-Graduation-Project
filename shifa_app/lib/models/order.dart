import 'package:flutter/material.dart';

import '../l10n/app_locale.dart';
import 'json_helpers.dart';
import '../theme_tokens.dart';

class OrderLine {
  const OrderLine({
    required this.medicineId,
    required this.name,
    required this.strength,
    required this.quantity,
    required this.unitPrice,
    required this.requiresPrescription,
  });

  factory OrderLine.fromJson(Map<String, dynamic> json) => OrderLine(
    medicineId: asInt(json['medicineId']),
    name: asString(json['name']),
    strength: asString(json['strength']),
    quantity: asInt(json['quantity']),
    unitPrice: asDouble(json['unitPrice']),
    requiresPrescription: json['requiresPrescription'] == true,
  );

  final int medicineId;
  final String name;
  final String strength;
  final int quantity;
  final double unitPrice;
  final bool requiresPrescription;

  double get lineTotal => unitPrice * quantity;
}

class PrescriptionInfo {
  const PrescriptionInfo({
    required this.id,
    required this.originalName,
    required this.mimeType,
    required this.status,
    this.reviewNote,
    this.createdAt,
  });

  factory PrescriptionInfo.fromJson(Map<String, dynamic> json) =>
      PrescriptionInfo(
        id: asInt(json['id']),
        originalName: asString(json['originalName']),
        mimeType: asString(json['mimeType']),
        status: asString(json['status']),
        reviewNote: asStringOrNull(json['reviewNote']),
        createdAt: asDateTime(json['createdAt']),
      );

  final int id;
  final String originalName;
  final String mimeType;

  /// `pending`, `approved` or `rejected`.
  final String status;
  final String? reviewNote;
  final DateTime? createdAt;

  bool get isImage => mimeType.startsWith('image/');
}

class OrderRating {
  const OrderRating({required this.id, required this.stars, this.comment});

  factory OrderRating.fromJson(Map<String, dynamic> json) => OrderRating(
    id: asInt(json['id']),
    stars: asInt(json['stars']),
    comment: asStringOrNull(json['comment']),
  );

  final int id;
  final int stars;
  final String? comment;
}

/// One row of an order list (patient or pharmacy).
class OrderSummary {
  const OrderSummary({
    required this.id,
    required this.status,
    required this.fulfillment,
    required this.total,
    this.createdAt,
    this.pharmacyName,
    this.customerName,
    this.itemCount = 0,
    this.pendingPrescriptions = 0,
  });

  factory OrderSummary.fromJson(Map<String, dynamic> json) => OrderSummary(
    id: asInt(json['id']),
    status: asString(json['status']),
    fulfillment: asString(json['fulfillment']),
    total: asDouble(json['total']),
    createdAt: asDateTime(json['createdAt']),
    pharmacyName: asStringOrNull(json['pharmacyName']),
    customerName: asStringOrNull(json['customerName']),
    itemCount: asInt(json['itemCount']),
    pendingPrescriptions: asInt(json['pendingPrescriptions']),
  );

  final int id;
  final String status;
  final String fulfillment;
  final double total;
  final DateTime? createdAt;
  final String? pharmacyName;
  final String? customerName;
  final int itemCount;
  final int pendingPrescriptions;
}

class OrderDetail {
  const OrderDetail({
    required this.id,
    required this.pharmacyId,
    required this.pharmacyName,
    required this.customerName,
    required this.fulfillment,
    this.deliveryAddress,
    this.deliveryArea,
    required this.deliveryFee,
    required this.status,
    required this.total,
    this.notes,
    this.cancelReason,
    this.createdAt,
    required this.items,
    required this.prescriptions,
    this.rating,
    this.nextStatuses = const [],
  });

  factory OrderDetail.fromJson(Map<String, dynamic> json) => OrderDetail(
    id: asInt(json['id']),
    pharmacyId: asInt(json['pharmacyId']),
    pharmacyName: asString(json['pharmacyName']),
    customerName: asString(json['customerName']),
    fulfillment: asString(json['fulfillment']),
    deliveryAddress: asStringOrNull(json['deliveryAddress']),
    deliveryArea: asStringOrNull(json['deliveryArea']),
    deliveryFee: asDouble(json['deliveryFee']),
    status: asString(json['status']),
    total: asDouble(json['total']),
    notes: asStringOrNull(json['notes']),
    cancelReason: asStringOrNull(json['cancelReason']),
    createdAt: asDateTime(json['createdAt']),
    items: asMapList(json['items']).map(OrderLine.fromJson).toList(),
    prescriptions: asMapList(json['prescriptions'])
        .map(PrescriptionInfo.fromJson)
        .toList(),
    rating: json['rating'] is Map<String, dynamic>
        ? OrderRating.fromJson(json['rating'] as Map<String, dynamic>)
        : null,
    nextStatuses: json['nextStatuses'] is List
        ? (json['nextStatuses'] as List).whereType<String>().toList()
        : const [],
  );

  final int id;
  final int pharmacyId;
  final String pharmacyName;
  final String customerName;
  final String fulfillment;
  final String? deliveryAddress;
  final String? deliveryArea;
  final double deliveryFee;
  final String status;
  final double total;
  final String? notes;

  /// Why the platform cancelled the order, when it did.
  final String? cancelReason;
  final DateTime? createdAt;
  final List<OrderLine> items;
  final List<PrescriptionInfo> prescriptions;
  final OrderRating? rating;

  /// Only filled for pharmacy admins: the statuses this order may move to.
  final List<String> nextStatuses;

  bool get isDelivery => fulfillment == 'delivery';
  double get itemsTotal => total - deliveryFee;
  bool get needsPrescription => status == 'awaiting_prescription';

  bool get canCancel =>
      status == 'awaiting_prescription' || status == 'pending';
  bool get canRate => status == 'completed' && rating == null;
  bool get hasPendingPrescription =>
      prescriptions.any((p) => p.status == 'pending');
}

/// The steps of a normal order, in order, for the progress bar. `out_for_delivery` and
/// `ready` are the two ways to reach the end, depending on pickup or delivery.
List<String> orderSteps({required bool delivery}) => [
  'pending',
  'confirmed',
  'preparing',
  delivery ? 'out_for_delivery' : 'ready',
  'completed',
];

enum OrderTrackingKind {
  awaitingPrescription,
  inProgress,
  rejected,
  cancelled,
  unexpected,
}

class OrderTrackingState {
  const OrderTrackingState(this.kind, {this.currentStageIndex});

  final OrderTrackingKind kind;
  final int? currentStageIndex;
}

/// Maps only statuses in the backend's documented flow to a progress stage.
/// Prescription waiting and terminal or unknown statuses are handled separately.
OrderTrackingState orderTrackingState({
  required String status,
  required bool delivery,
}) {
  if (status == 'awaiting_prescription') {
    return const OrderTrackingState(OrderTrackingKind.awaitingPrescription);
  }
  if (status == 'rejected') {
    return const OrderTrackingState(OrderTrackingKind.rejected);
  }
  if (status == 'cancelled') {
    return const OrderTrackingState(OrderTrackingKind.cancelled);
  }

  final currentStageIndex = orderSteps(delivery: delivery).indexOf(status);
  if (currentStageIndex < 0) {
    return const OrderTrackingState(OrderTrackingKind.unexpected);
  }
  return OrderTrackingState(
    OrderTrackingKind.inProgress,
    currentStageIndex: currentStageIndex,
  );
}

bool isFinishedBadly(String status) =>
    status == 'rejected' || status == 'cancelled';

String orderStatusLabel(BuildContext context, String status) =>
    switch (status) {
      'awaiting_prescription' => context.tr(
        'بانتظار الوصفة',
        'Waiting for prescription',
      ),
      'pending' => context.tr(
        'بانتظار موافقة الصيدلية',
        'Waiting for the pharmacy',
      ),
      'confirmed' => context.tr('تم التأكيد', 'Confirmed'),
      'preparing' => context.tr('قيد التجهيز', 'Being prepared'),
      'ready' => context.tr('جاهز للاستلام', 'Ready for pickup'),
      'out_for_delivery' => context.tr('في الطريق إليك', 'Out for delivery'),
      'completed' => context.tr('مكتمل', 'Completed'),
      'rejected' => context.tr('مرفوض', 'Rejected'),
      'cancelled' => context.tr('ملغى', 'Cancelled'),
      _ => status,
    };

Color orderStatusColor(String status) => switch (status) {
  'completed' => ShifaColors.success,
  'rejected' || 'cancelled' => ShifaColors.error,
  'awaiting_prescription' => ShifaColors.warning,
  _ => ShifaColors.info,
};

String prescriptionStatusLabel(BuildContext context, String status) =>
    switch (status) {
      'pending' => context.tr('قيد المراجعة', 'Under review'),
      'approved' => context.tr('تمت الموافقة', 'Approved'),
      'rejected' => context.tr('مرفوضة', 'Rejected'),
      _ => status,
    };
