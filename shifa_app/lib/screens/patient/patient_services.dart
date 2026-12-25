import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';

/// One page of the patient app that the home page and the "all services" page link to.
class PatientService {
  const PatientService({
    required this.icon,
    required this.arabic,
    required this.english,
    required this.descriptionArabic,
    required this.descriptionEnglish,
    required this.route,
  });

  final IconData icon;
  final String arabic;
  final String english;
  final String descriptionArabic;
  final String descriptionEnglish;
  final String route;

  String title(BuildContext context) => context.tr(arabic, english);

  String description(BuildContext context) =>
      context.tr(descriptionArabic, descriptionEnglish);
}

class PatientServiceGroup {
  const PatientServiceGroup(this.arabic, this.english, this.services);

  final String arabic;
  final String english;
  final List<PatientService> services;

  String title(BuildContext context) => context.tr(arabic, english);
}

/// Every patient service, grouped the way the sidebar groups them.
const patientServiceGroups = <PatientServiceGroup>[
  PatientServiceGroup('تصفّح وقارن', 'Browse and compare', [
    PatientService(
      icon: Icons.medication_outlined,
      arabic: 'الأدوية',
      english: 'Medicines',
      descriptionArabic: 'ابحث عن دواء وقارن أسعاره بين الصيدليات.',
      descriptionEnglish: 'Search a medicine and compare its prices.',
      route: AppRoutes.patientMedicines,
    ),
    PatientService(
      icon: Icons.local_pharmacy_outlined,
      arabic: 'الصيدليات',
      english: 'Pharmacies',
      descriptionArabic: 'دليل الصيدليات وساعات عملها وخدماتها.',
      descriptionEnglish: 'Pharmacy directory, hours and services.',
      route: AppRoutes.patientPharmacies,
    ),
    PatientService(
      icon: Icons.map_outlined,
      arabic: 'الخريطة والحواجز',
      english: 'Map and checkpoints',
      descriptionArabic: 'مواقع الصيدليات على الخريطة.',
      descriptionEnglish: 'Pharmacy locations on the map.',
      route: AppRoutes.patientPharmacyMap,
    ),
    PatientService(
      icon: Icons.traffic_outlined,
      arabic: 'حالة الحواجز',
      english: 'Checkpoints',
      descriptionArabic: 'آخر تحديثات الحواجز من تطبيق رايح وين؟.',
      descriptionEnglish: 'Latest checkpoint updates from Aween Rayeh.',
      route: AppRoutes.patientCheckpoints,
    ),
    PatientService(
      icon: Icons.spa_outlined,
      arabic: 'منتجات صحية وتجميلية',
      english: 'Health and beauty',
      descriptionArabic: 'منتجات العناية والمكمّلات من الصيدليات.',
      descriptionEnglish: 'Care products and supplements.',
      route: AppRoutes.patientHealthProducts,
    ),
    PatientService(
      icon: Icons.favorite_border_rounded,
      arabic: 'المفضلة',
      english: 'Favorites',
      descriptionArabic: 'الأدوية والصيدليات التي حفظتها.',
      descriptionEnglish: 'Medicines and pharmacies you saved.',
      route: AppRoutes.patientFavorites,
    ),
  ]),
  PatientServiceGroup('طلباتك', 'Your orders', [
    PatientService(
      icon: Icons.shopping_basket_outlined,
      arabic: 'سلة المشتريات',
      english: 'Cart',
      descriptionArabic: 'راجع ما أضفته قبل إتمام الطلب.',
      descriptionEnglish: 'Review what you added before ordering.',
      route: AppRoutes.patientCart,
    ),
    PatientService(
      icon: Icons.receipt_long_outlined,
      arabic: 'طلباتي',
      english: 'My orders',
      descriptionArabic: 'تابع حالة طلباتك الحالية والسابقة.',
      descriptionEnglish: 'Follow your current and past orders.',
      route: AppRoutes.patientOrders,
    ),
    PatientService(
      icon: Icons.document_scanner_outlined,
      arabic: 'قراءة الوصفة',
      english: 'Read a prescription',
      descriptionArabic: 'صوّر وصفتك لنجد أدويتها ونضيفها إلى السلة.',
      descriptionEnglish: 'Snap your prescription to find its medicines and add them to the cart.',
      route: AppRoutes.patientPrescriptionReader,
    ),
  ]),
  PatientServiceGroup('صحتك', 'Your health', [
    PatientService(
      icon: Icons.health_and_safety_outlined,
      arabic: 'المساعد الصحي',
      english: 'Health assistant',
      descriptionArabic: 'اسأل عن الأعراض والأعشاب والأدوية والتطعيمات.',
      descriptionEnglish: 'Ask about symptoms, herbs, medicines and vaccines.',
      route: AppRoutes.patientHealthAssistant,
    ),
    PatientService(
      icon: Icons.restaurant_outlined,
      arabic: 'مساعد الوجبات',
      english: 'Meal assistant',
      descriptionArabic: 'صوّر وجبتك واعرف سعراتها وفوائدها ومحاذيرها.',
      descriptionEnglish: 'Snap your meal to see its calories, benefits and cautions.',
      route: AppRoutes.patientMealAssistant,
    ),
    PatientService(
      icon: Icons.alarm_outlined,
      arabic: 'تذكير الأدوية',
      english: 'Medication reminders',
      descriptionArabic: 'جدول جرعاتك وتنبيهات مواعيدها.',
      descriptionEnglish: 'Your dose schedule and its alerts.',
      route: AppRoutes.patientReminders,
    ),
    PatientService(
      icon: Icons.monitor_heart_outlined,
      arabic: 'قياساتي الصحية',
      english: 'My health readings',
      descriptionArabic: 'السكر والضغط والوزن والنبض مع رسم بياني.',
      descriptionEnglish: 'Blood sugar, pressure, weight and pulse on a chart.',
      route: AppRoutes.patientHealthReadings,
    ),
    PatientService(
      icon: Icons.insert_chart_outlined_rounded,
      arabic: 'تقريري الشهري',
      english: 'My monthly report',
      descriptionArabic: 'ملخص ذكي لقياساتك وأدويتك تعرضه على طبيبك.',
      descriptionEnglish: 'A smart summary of your readings and doses for your doctor.',
      route: AppRoutes.patientHealthReport,
    ),
    PatientService(
      icon: Icons.medical_services_outlined,
      arabic: 'صندوق أدويتي',
      english: 'My medicine box',
      descriptionArabic: 'أدوية بيتك وتواريخ انتهائها.',
      descriptionEnglish: 'Medicines at home and their expiry dates.',
      route: AppRoutes.patientHomeMedicines,
    ),
    PatientService(
      icon: Icons.vaccines_outlined,
      arabic: 'تطعيمات الأطفال',
      english: 'Child vaccinations',
      descriptionArabic: 'جدول التطعيمات لكل طفل مع المواعيد.',
      descriptionEnglish: 'A vaccine schedule for each child.',
      route: AppRoutes.patientVaccinations,
    ),
    PatientService(
      icon: Icons.family_restroom_rounded,
      arabic: 'منظّم أدوية العائلة',
      english: 'Family organizer',
      descriptionArabic: 'أدوية أفراد العائلة في مكان واحد.',
      descriptionEnglish: 'Every family member\'s medicines in one place.',
      route: AppRoutes.patientFamilyOrganizer,
    ),
    PatientService(
      icon: Icons.support_agent_rounded,
      arabic: 'مساعد الأدوية',
      english: 'Medicine assistant',
      descriptionArabic: 'معلومات عن الدواء من نشرة OpenFDA.',
      descriptionEnglish: 'Medicine information from OpenFDA labels.',
      route: AppRoutes.patientAssistant,
    ),
    PatientService(
      icon: Icons.fact_check_outlined,
      arabic: 'فحص التعارض',
      english: 'Interaction check',
      descriptionArabic: 'ما تقوله النشرة عن تداخل أدويتك مع بعضها ومع الأعشاب.',
      descriptionEnglish: 'What the labels say about your medicines with each other and with herbs.',
      route: AppRoutes.patientInteractionCheck,
    ),
    PatientService(
      icon: Icons.menu_book_outlined,
      arabic: 'الإرشادات',
      english: 'Guidelines',
      descriptionArabic: 'إرشادات صحية عامة وآمنة.',
      descriptionEnglish: 'General, safe health guidance.',
      route: AppRoutes.patientGuidelines,
    ),
  ]),
  PatientServiceGroup('المجتمع والعطاء', 'Community and giving', [
    PatientService(
      icon: Icons.forum_outlined,
      arabic: 'منتدى الصحة',
      english: 'Health forum',
      descriptionArabic: 'منشورات ونصائح صحية من المجتمع.',
      descriptionEnglish: 'Posts and health tips from the community.',
      route: AppRoutes.patientForum,
    ),
    PatientService(
      icon: Icons.volunteer_activism_outlined,
      arabic: 'التبرع بالأدوية',
      english: 'Donate medicines',
      descriptionArabic: 'تبرّع بدواء غير منتهي لمن يحتاجه.',
      descriptionEnglish: 'Donate an unexpired medicine to someone in need.',
      route: AppRoutes.patientMedicineDonation,
    ),
    PatientService(
      icon: Icons.redeem_outlined,
      arabic: 'المكافآت',
      english: 'Rewards',
      descriptionArabic: 'نقاطك ومكافآتك على استخدام شفاء.',
      descriptionEnglish: 'Your points and rewards.',
      route: AppRoutes.patientRewards,
    ),
  ]),
  PatientServiceGroup('حسابك', 'Your account', [
    PatientService(
      icon: Icons.notifications_none_rounded,
      arabic: 'التنبيهات',
      english: 'Notifications',
      descriptionArabic: 'تنبيهات الجرعات والانتهاء والتوفر.',
      descriptionEnglish: 'Dose, expiry and availability alerts.',
      route: AppRoutes.patientNotifications,
    ),
    PatientService(
      icon: Icons.person_outline_rounded,
      arabic: 'حسابي',
      english: 'My account',
      descriptionArabic: 'معلوماتك وعناوينك وإعداداتك.',
      descriptionEnglish: 'Your details, addresses and settings.',
      route: AppRoutes.patientAccount,
    ),
    PatientService(
      icon: Icons.support_agent_outlined,
      arabic: 'الدعم',
      english: 'Support',
      descriptionArabic: 'تواصل معنا أو أرسل شكوى.',
      descriptionEnglish: 'Contact us or send a complaint.',
      route: AppRoutes.patientSupport,
    ),
    PatientService(
      icon: Icons.storefront_outlined,
      arabic: 'سجّل صيدليتك',
      english: 'Register a pharmacy',
      descriptionArabic: 'قدّم طلبًا لإضافة صيدليتك إلى شفاء.',
      descriptionEnglish: 'Apply to add your pharmacy to Shifa.',
      route: AppRoutes.patientPharmacyApplication,
    ),
  ]),
];

/// The eight services shown on the home page, picked from the full list by route.
/// The AI helpers have their own section on the home page, so they are not here.
const homeServiceRoutes = <String>[
  AppRoutes.patientMedicines,
  AppRoutes.patientPharmacies,
  AppRoutes.patientOrders,
  AppRoutes.patientReminders,
  AppRoutes.patientCheckpoints,
  AppRoutes.patientVaccinations,
  AppRoutes.patientHomeMedicines,
  AppRoutes.patientForum,
];

List<PatientService> get homeServices => [
  for (final route in homeServiceRoutes)
    for (final group in patientServiceGroups)
      for (final service in group.services)
        if (service.route == route) service,
];
