import 'package:flutter/material.dart';

/// Static presentation samples for sections without a platform-wide feed API.
/// These items are illustrative and must never be treated as live platform data.
class PlatformActivityPreview {
  const PlatformActivityPreview({
    required this.icon,
    required this.titleAr,
    required this.titleEn,
    required this.detailAr,
    required this.detailEn,
  });

  final IconData icon;
  final String titleAr;
  final String titleEn;
  final String detailAr;
  final String detailEn;
}

class PlatformOrderPreview {
  const PlatformOrderPreview({
    required this.reference,
    required this.pharmacyAr,
    required this.pharmacyEn,
    required this.statusAr,
    required this.statusEn,
    required this.total,
  });

  final String reference;
  final String pharmacyAr;
  final String pharmacyEn;
  final String statusAr;
  final String statusEn;
  final double total;
}

const platformActivityPreview = <PlatformActivityPreview>[
  PlatformActivityPreview(
    icon: Icons.person_add_alt_1_rounded,
    titleAr: 'تسجيل حساب مريض جديد',
    titleEn: 'New patient account registered',
    detailAr: 'معاينة توضيحية',
    detailEn: 'Illustrative preview',
  ),
  PlatformActivityPreview(
    icon: Icons.local_pharmacy_outlined,
    titleAr: 'إضافة صيدلية إلى المنصة',
    titleEn: 'Pharmacy added to the platform',
    detailAr: 'معاينة توضيحية',
    detailEn: 'Illustrative preview',
  ),
  PlatformActivityPreview(
    icon: Icons.inventory_2_outlined,
    titleAr: 'تحديث قائمة الأدوية',
    titleEn: 'Medicine catalog updated',
    detailAr: 'معاينة توضيحية',
    detailEn: 'Illustrative preview',
  ),
];

const platformOrderPreview = <PlatformOrderPreview>[
  PlatformOrderPreview(
    reference: 'DEMO-01',
    pharmacyAr: 'صيدلية الأمل',
    pharmacyEn: 'Hope Pharmacy',
    statusAr: 'قيد التجهيز',
    statusEn: 'Preparing',
    total: 42.50,
  ),
  PlatformOrderPreview(
    reference: 'DEMO-02',
    pharmacyAr: 'صيدلية الشفاء',
    pharmacyEn: 'Shifa Pharmacy',
    statusAr: 'تم التوصيل',
    statusEn: 'Delivered',
    total: 28.00,
  ),
  PlatformOrderPreview(
    reference: 'DEMO-03',
    pharmacyAr: 'صيدلية النور',
    pharmacyEn: 'Al Noor Pharmacy',
    statusAr: 'بانتظار المراجعة',
    statusEn: 'Awaiting review',
    total: 67.25,
  ),
];
