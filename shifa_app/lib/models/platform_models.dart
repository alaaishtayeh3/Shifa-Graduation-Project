// What the platform publishes and handles: its rules, videos, announcements,
// complaints, pharmacy applications, products, the activity log and its orders.
import 'json_helpers.dart';

/// Platform-wide rules the administrator controls.
class PlatformRules {
  const PlatformRules({
    this.acceptApplications = true,
    this.deliveryEnabled = true,
    this.donationsOpen = true,
    this.maintenanceMode = false,
  });

  factory PlatformRules.fromJson(Map<String, dynamic> json) => PlatformRules(
    acceptApplications: json['acceptApplications'] != false,
    deliveryEnabled: json['deliveryEnabled'] != false,
    donationsOpen: json['donationsOpen'] != false,
    maintenanceMode: json['maintenanceMode'] == true,
  );

  final bool acceptApplications;
  final bool deliveryEnabled;
  final bool donationsOpen;
  final bool maintenanceMode;
}

class GuideVideo {
  const GuideVideo({
    required this.id,
    required this.titleArabic,
    required this.titleEnglish,
    required this.url,
  });

  factory GuideVideo.fromJson(Map<String, dynamic> json) => GuideVideo(
    id: asInt(json['id']),
    titleArabic: asString(json['titleArabic']),
    titleEnglish: asString(json['titleEnglish']),
    url: asString(json['url']),
  );

  final int id;
  final String titleArabic;
  final String titleEnglish;
  final String url;
}

class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.body,
    this.audience,
    this.createdAt,
  });

  factory Announcement.fromJson(Map<String, dynamic> json) => Announcement(
    id: asInt(json['id']),
    title: asString(json['title']),
    body: asString(json['body']),
    audience: asStringOrNull(json['audience']),
    createdAt: asDateTime(json['createdAt']),
  );

  final int id;
  final String title;
  final String body;

  /// `all`, `patients` or `pharmacies`; only the administrator is told.
  final String? audience;
  final DateTime? createdAt;
}

class Complaint {
  const Complaint({
    required this.id,
    required this.subject,
    required this.body,
    required this.status,
    this.priority = 'normal',
    this.reply,
    this.orderId,
    this.createdAt,
    this.fromName,
    this.fromEmail,
    this.pharmacyName,
    this.handlerName,
  });

  factory Complaint.fromJson(Map<String, dynamic> json) => Complaint(
    id: asInt(json['id']),
    subject: asString(json['subject']),
    body: asString(json['body']),
    status: asString(json['status']),
    priority: asString(json['priority'], 'normal'),
    reply: asStringOrNull(json['reply']),
    orderId: json['orderId'] is num ? (json['orderId'] as num).toInt() : null,
    createdAt: asDateTime(json['createdAt']),
    fromName: asStringOrNull(json['fromName']),
    fromEmail: asStringOrNull(json['fromEmail']),
    pharmacyName: asStringOrNull(json['pharmacyName']),
    handlerName: asStringOrNull(json['handlerName']),
  );

  final int id;
  final String subject;
  final String body;

  /// `open`, `in_progress` or `closed`.
  final String status;

  /// `low`, `normal` or `high`.
  final String priority;
  final String? reply;
  final int? orderId;
  final DateTime? createdAt;
  final String? fromName;
  final String? fromEmail;
  final String? pharmacyName;
  final String? handlerName;
}

class PharmacyApplication {
  const PharmacyApplication({
    required this.id,
    required this.pharmacyName,
    required this.area,
    required this.address,
    required this.phone,
    required this.licenseNumber,
    required this.status,
    this.reviewNote,
    this.createdAt,
    this.applicantName,
    this.applicantEmail,
  });

  factory PharmacyApplication.fromJson(Map<String, dynamic> json) =>
      PharmacyApplication(
        id: asInt(json['id']),
        pharmacyName: asString(json['pharmacyName']),
        area: asString(json['area']),
        address: asString(json['address']),
        phone: asString(json['phone']),
        licenseNumber: asString(json['licenseNumber']),
        status: asString(json['status']),
        reviewNote: asStringOrNull(json['reviewNote']),
        createdAt: asDateTime(json['createdAt']),
        applicantName: asStringOrNull(json['applicantName']),
        applicantEmail: asStringOrNull(json['applicantEmail']),
      );

  final int id;
  final String pharmacyName;
  final String area;
  final String address;
  final String phone;
  final String licenseNumber;

  /// `pending`, `approved` or `rejected`.
  final String status;
  final String? reviewNote;
  final DateTime? createdAt;
  final String? applicantName;
  final String? applicantEmail;
}

/// A health or beauty product a pharmacy sells.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    this.available = true,
    this.pharmacyId,
    this.pharmacyName,
    this.area,
    this.phone,
  });

  factory Product.fromJson(Map<String, dynamic> json) => Product(
    id: asInt(json['id']),
    name: asString(json['name']),
    category: asString(json['category']),
    price: asDouble(json['price']),
    available: json['available'] != false,
    pharmacyId: json['pharmacyId'] is num
        ? (json['pharmacyId'] as num).toInt()
        : null,
    pharmacyName: asStringOrNull(json['pharmacyName']),
    area: asStringOrNull(json['area']),
    phone: asStringOrNull(json['phone']),
  );

  final int id;
  final String name;
  final String category;
  final double price;
  final bool available;

  /// The seller, filled in on the patient's pages.
  final int? pharmacyId;
  final String? pharmacyName;
  final String? area;
  final String? phone;
}

class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.actorName,
    required this.action,
    required this.target,
    this.createdAt,
  });

  factory AuditEntry.fromJson(Map<String, dynamic> json) => AuditEntry(
    id: asInt(json['id']),
    actorName: asString(json['actorName']),
    action: asString(json['action']),
    target: asString(json['target']),
    createdAt: asDateTime(json['createdAt']),
  );

  final int id;
  final String actorName;
  final String action;
  final String target;
  final DateTime? createdAt;
}

/// One order in the administrator's list.
class AdminOrderRow {
  const AdminOrderRow({
    required this.id,
    required this.status,
    required this.fulfillment,
    required this.total,
    required this.customerName,
    required this.pharmacyName,
    required this.itemCount,
    this.createdAt,
  });

  factory AdminOrderRow.fromJson(Map<String, dynamic> json) => AdminOrderRow(
    id: asInt(json['id']),
    status: asString(json['status']),
    fulfillment: asString(json['fulfillment']),
    total: asDouble(json['total']),
    customerName: asString(json['customerName']),
    pharmacyName: asString(json['pharmacyName']),
    itemCount: asInt(json['itemCount']),
    createdAt: asDateTime(json['createdAt']),
  );

  final int id;
  final String status;
  final String fulfillment;
  final double total;
  final String customerName;
  final String pharmacyName;
  final int itemCount;
  final DateTime? createdAt;
}
