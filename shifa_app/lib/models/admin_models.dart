import 'package:flutter/material.dart';

import '../l10n/app_locale.dart';
import 'json_helpers.dart';
import '../theme_tokens.dart';

/// One medicine in a pharmacy's stock.
class InventoryItem {
  const InventoryItem({
    required this.medicineId,
    required this.name,
    required this.genericName,
    required this.strength,
    required this.price,
    required this.available,
    this.quantity,
    this.lowStockThreshold = 5,
    this.expiryDate,
  });

  factory InventoryItem.fromJson(Map<String, dynamic> json) => InventoryItem(
    medicineId: asInt(json['medicineId']),
    name: asString(json['name']),
    genericName: asString(json['genericName']),
    strength: asString(json['strength']),
    price: asDouble(json['price']),
    available: json['available'] == true,
    quantity: json['quantity'] is num
        ? (json['quantity'] as num).toInt()
        : null,
    lowStockThreshold: asInt(json['lowStockThreshold'], 5),
    expiryDate: asStringOrNull(json['expiryDate']),
  );

  final int medicineId;
  final String name;
  final String genericName;
  final String strength;
  final double price;
  final bool available;

  /// Null when the pharmacy does not count units of this medicine.
  final int? quantity;
  final int lowStockThreshold;

  /// YYYY-MM-DD
  final String? expiryDate;
}

class StockAlert {
  const StockAlert({
    required this.medicineId,
    required this.name,
    required this.type,
    required this.severity,
    this.quantity,
    this.expiryDate,
    this.daysLeft,
  });

  factory StockAlert.fromJson(Map<String, dynamic> json) => StockAlert(
    medicineId: asInt(json['medicineId']),
    name: asString(json['name']),
    type: asString(json['type']),
    severity: asString(json['severity']),
    quantity: json['quantity'] is num
        ? (json['quantity'] as num).toInt()
        : null,
    expiryDate: asStringOrNull(json['expiryDate']),
    daysLeft: json['daysLeft'] is num
        ? (json['daysLeft'] as num).toInt()
        : null,
  );

  final int medicineId;
  final String name;

  /// `expired`, `out_of_stock`, `expiring_soon` or `low_stock`.
  final String type;
  final String severity;
  final int? quantity;
  final String? expiryDate;
  final int? daysLeft;

  Color get color =>
      severity == 'urgent' ? ShifaColors.error : ShifaColors.warning;

  String message(BuildContext context) => switch (type) {
    'expired' => context.tr(
      '$name منتهي الصلاحية منذ ${-(daysLeft ?? 0)} يوم.',
      '$name expired ${-(daysLeft ?? 0)} day(s) ago.',
    ),
    'out_of_stock' => context.tr('$name نفدت كميته.', '$name is out of stock.'),
    'expiring_soon' => context.tr(
      '$name تنتهي صلاحيته بعد $daysLeft يوم.',
      '$name expires in $daysLeft day(s).',
    ),
    'low_stock' => context.tr(
      '$name قليل: بقي $quantity.',
      '$name is running low: $quantity left.',
    ),
    _ => name,
  };
}

class PharmacyAlerts {
  const PharmacyAlerts({
    required this.pendingOrders,
    required this.prescriptionsToReview,
    required this.alerts,
  });

  factory PharmacyAlerts.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'] is Map<String, dynamic>
        ? json['summary'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return PharmacyAlerts(
      pendingOrders: asInt(summary['pendingOrders']),
      prescriptionsToReview: asInt(summary['prescriptionsToReview']),
      alerts: asMapList(json['alerts']).map(StockAlert.fromJson).toList(),
    );
  }

  final int pendingOrders;
  final int prescriptionsToReview;
  final List<StockAlert> alerts;
}

/// The numbers in a sales report for a date range.
class ReportSummary {
  const ReportSummary({
    required this.from,
    required this.to,
    required this.totalOrders,
    required this.byStatus,
    required this.revenue,
    required this.itemsRevenue,
    required this.deliveryFees,
    required this.averageOrderValue,
    required this.cancellationRate,
    required this.pickupOrders,
    required this.pickupRevenue,
    required this.deliveryOrders,
    required this.deliveryRevenue,
    required this.ratingCount,
    this.ratingAverage,
    required this.prescriptionsApproved,
    required this.prescriptionsRejected,
    this.platform,
  });

  factory ReportSummary.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> section(Object? value) =>
        value is Map<String, dynamic> ? value : const <String, dynamic>{};
    final range = section(json['range']);
    final orders = section(json['orders']);
    final fulfillment = section(json['completedByFulfillment']);
    final pickup = section(fulfillment['pickup']);
    final delivery = section(fulfillment['delivery']);
    final ratings = section(json['ratings']);
    final prescriptions = section(json['prescriptionsReviewed']);
    final byStatus = section(orders['byStatus']);
    return ReportSummary(
      from: asString(range['from']),
      to: asString(range['to']),
      totalOrders: asInt(orders['total']),
      byStatus: {for (final e in byStatus.entries) e.key: asInt(e.value)},
      revenue: asDouble(json['revenue']),
      itemsRevenue: asDouble(json['itemsRevenue']),
      deliveryFees: asDouble(json['deliveryFees']),
      averageOrderValue: asDouble(json['averageOrderValue']),
      cancellationRate: asDouble(json['cancellationRate']),
      pickupOrders: asInt(pickup['orders']),
      pickupRevenue: asDouble(pickup['revenue']),
      deliveryOrders: asInt(delivery['orders']),
      deliveryRevenue: asDouble(delivery['revenue']),
      ratingCount: asInt(ratings['count']),
      ratingAverage: ratings['average'] is num
          ? (ratings['average'] as num).toDouble()
          : null,
      prescriptionsApproved: asInt(prescriptions['approved']),
      prescriptionsRejected: asInt(prescriptions['rejected']),
      platform: json['platform'] is Map<String, dynamic>
          ? PlatformSection.fromJson(json['platform'] as Map<String, dynamic>)
          : null,
    );
  }

  final String from;
  final String to;
  final int totalOrders;
  final Map<String, int> byStatus;
  final double revenue;
  final double itemsRevenue;
  final double deliveryFees;
  final double averageOrderValue;

  /// 0 to 1.
  final double cancellationRate;
  final int pickupOrders;
  final double pickupRevenue;
  final int deliveryOrders;
  final double deliveryRevenue;
  final int ratingCount;
  final double? ratingAverage;
  final int prescriptionsApproved;
  final int prescriptionsRejected;

  /// Only in platform reports.
  final PlatformSection? platform;

  int get completedOrders => byStatus['completed'] ?? 0;
}

class PlatformSection {
  const PlatformSection({
    required this.usersTotal,
    required this.usersNew,
    required this.usersByRole,
    required this.pharmaciesTotal,
    required this.pharmaciesActive,
    required this.medicinesInCatalog,
    required this.donationsSubmitted,
    required this.donationsByStatus,
  });

  factory PlatformSection.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> section(Object? value) =>
        value is Map<String, dynamic> ? value : const <String, dynamic>{};
    final users = section(json['users']);
    final pharmacies = section(json['pharmacies']);
    final donations = section(json['donations']);
    return PlatformSection(
      usersTotal: asInt(users['total']),
      usersNew: asInt(users['new']),
      usersByRole: {
        for (final e in section(users['byRole']).entries) e.key: asInt(e.value),
      },
      pharmaciesTotal: asInt(pharmacies['total']),
      pharmaciesActive: asInt(pharmacies['withCompletedOrders']),
      medicinesInCatalog: asInt(json['medicinesInCatalog']),
      donationsSubmitted: asInt(donations['submitted']),
      donationsByStatus: {
        for (final e in section(donations['byStatus']).entries)
          e.key: asInt(e.value),
      },
    );
  }

  final int usersTotal;
  final int usersNew;
  final Map<String, int> usersByRole;
  final int pharmaciesTotal;
  final int pharmaciesActive;
  final int medicinesInCatalog;
  final int donationsSubmitted;
  final Map<String, int> donationsByStatus;
}

class SalesDay {
  const SalesDay({
    required this.date,
    required this.orders,
    required this.completed,
    required this.revenue,
  });

  factory SalesDay.fromJson(Map<String, dynamic> json) => SalesDay(
    date: asString(json['date']),
    orders: asInt(json['orders']),
    completed: asInt(json['completed']),
    revenue: asDouble(json['revenue']),
  );

  final String date;
  final int orders;
  final int completed;
  final double revenue;
}

class TopMedicine {
  const TopMedicine({
    required this.medicineId,
    required this.name,
    required this.strength,
    required this.units,
    required this.revenue,
    required this.orders,
  });

  factory TopMedicine.fromJson(Map<String, dynamic> json) => TopMedicine(
    medicineId: asInt(json['medicineId']),
    name: asString(json['name']),
    strength: asString(json['strength']),
    units: asInt(json['units']),
    revenue: asDouble(json['revenue']),
    orders: asInt(json['orders']),
  );

  final int medicineId;
  final String name;
  final String strength;
  final int units;
  final double revenue;
  final int orders;
}

class TopPharmacy {
  const TopPharmacy({
    required this.pharmacyId,
    required this.name,
    required this.area,
    required this.completedOrders,
    required this.revenue,
    this.averageRating,
    required this.ratingCount,
  });

  factory TopPharmacy.fromJson(Map<String, dynamic> json) => TopPharmacy(
    pharmacyId: asInt(json['pharmacyId']),
    name: asString(json['name']),
    area: asString(json['area']),
    completedOrders: asInt(json['completedOrders']),
    revenue: asDouble(json['revenue']),
    averageRating: json['averageRating'] is num
        ? (json['averageRating'] as num).toDouble()
        : null,
    ratingCount: asInt(json['ratingCount']),
  );

  final int pharmacyId;
  final String name;
  final String area;
  final int completedOrders;
  final double revenue;
  final double? averageRating;
  final int ratingCount;
}

class PlatformStats {
  const PlatformStats({
    required this.users,
    required this.pharmacies,
    required this.medicines,
    required this.availableOffers,
    required this.orders,
    required this.donationsToReview,
    required this.ratings,
    this.pendingApplications = 0,
    this.openComplaints = 0,
  });

  factory PlatformStats.fromJson(Map<String, dynamic> json) => PlatformStats(
    users: asInt(json['users']),
    pharmacies: asInt(json['pharmacies']),
    medicines: asInt(json['medicines']),
    availableOffers: asInt(json['availableOffers']),
    orders: asInt(json['orders']),
    donationsToReview: asInt(json['donationsToReview']),
    ratings: asInt(json['ratings']),
    pendingApplications: asInt(json['pendingApplications']),
    openComplaints: asInt(json['openComplaints']),
  );

  final int users;
  final int pharmacies;
  final int medicines;
  final int availableOffers;
  final int orders;
  final int donationsToReview;
  final int ratings;
  final int pendingApplications;
  final int openComplaints;
}

/// An "I forgot my password" request waiting for an administrator.
class PasswordResetRequest {
  const PasswordResetRequest({
    required this.id,
    required this.user,
    this.phone,
    this.contact,
    this.createdAt,
  });

  factory PasswordResetRequest.fromJson(Map<String, dynamic> json) =>
      PasswordResetRequest(
        id: asInt(json['id']),
        user: AdminUser(
          id: asInt(json['userId']),
          name: asString(json['name']),
          email: asString(json['email']),
          role: asString(json['role']),
        ),
        phone: asStringOrNull(json['phone']),
        contact: asStringOrNull(json['contact']),
        createdAt: asDateTime(json['createdAt']),
      );

  final int id;
  final AdminUser user;

  /// The phone saved on the account, and the one typed in the request.
  final String? phone;
  final String? contact;
  final DateTime? createdAt;
}

class AdminUser {
  const AdminUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.createdAt,
    this.suspended = false,
  });

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
    id: asInt(json['id']),
    name: asString(json['name']),
    email: asString(json['email']),
    role: asString(json['role']),
    createdAt: asDateTime(json['createdAt']),
    suspended: json['suspended'] == true,
  );

  final int id;
  final String name;
  final String email;
  final String role;

  /// When the account was created.
  final DateTime? createdAt;

  /// A suspended account cannot sign in.
  final bool suspended;
}

class AdminPharmacy {
  const AdminPharmacy({
    required this.id,
    required this.name,
    required this.area,
    this.adminUserId,
    this.adminName,
    this.adminEmail,
    this.address,
    this.phone,
    this.licenseNumber,
    this.suspended = false,
  });

  factory AdminPharmacy.fromJson(Map<String, dynamic> json) => AdminPharmacy(
    id: asInt(json['id']),
    name: asString(json['name']),
    area: asString(json['area']),
    adminUserId: json['adminUserId'] is num
        ? (json['adminUserId'] as num).toInt()
        : null,
    adminName: asStringOrNull(json['adminName']),
    adminEmail: asStringOrNull(json['adminEmail']),
    address: asStringOrNull(json['address']),
    phone: asStringOrNull(json['phone']),
    licenseNumber: asStringOrNull(json['licenseNumber']),
    suspended: json['suspended'] == true,
  );

  final int id;
  final String name;
  final String area;
  final int? adminUserId;
  final String? adminName;
  final String? adminEmail;
  final String? address;
  final String? phone;
  final String? licenseNumber;

  /// Hidden from patients and taking no new orders.
  final bool suspended;
}

String roleLabel(BuildContext context, String role) => switch (role) {
  'patient' => context.tr('مريض', 'Patient'),
  'pharmacy_admin' => context.tr('مدير صيدلية', 'Pharmacy manager'),
  'platform_admin' => context.tr('مدير النظام', 'System administrator'),
  _ => role,
};
