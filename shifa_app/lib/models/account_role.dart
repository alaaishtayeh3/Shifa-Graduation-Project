import 'package:flutter/material.dart';

import '../app/app_routes.dart';

/// Roles the client knows how to present. The backend profile remains authoritative.
class AccountRole {
  const AccountRole({
    required this.id,
    required this.arabicTitle,
    required this.englishTitle,
    required this.englishDescription,
    required this.icon,
    required this.dashboardRoute,
  });

  final String id;
  final String arabicTitle;
  final String englishTitle;
  final String englishDescription;
  final IconData icon;
  final String dashboardRoute;

  static const patient = AccountRole(
    id: 'patient',
    arabicTitle: 'تسجيل دخول المريض',
    englishTitle: 'Patient Login',
    englishDescription:
        'Access medicines, pharmacies, your cart, orders, and account.',
    icon: Icons.person_rounded,
    dashboardRoute: AppRoutes.patientHome,
  );
  static const pharmacyAdmin = AccountRole(
    id: 'pharmacy_admin',
    arabicTitle: 'تسجيل دخول مسؤول الصيدلية',
    englishTitle: 'Pharmacy Admin Login',
    englishDescription:
        'Manage pharmacy orders, medicines, inventory, and reports.',
    icon: Icons.local_pharmacy_rounded,
    dashboardRoute: AppRoutes.pharmacyAdminDashboard,
  );
  static const platformAdmin = AccountRole(
    id: 'platform_admin',
    arabicTitle: 'تسجيل دخول مسؤول التطبيق',
    englishTitle: 'Platform Admin Login',
    englishDescription: 'Manage users, pharmacies, and platform operations.',
    icon: Icons.admin_panel_settings_rounded,
    dashboardRoute: AppRoutes.platformAdminOverview,
  );

  static const all = [patient, pharmacyAdmin, platformAdmin];

  static AccountRole? fromId(String? id) {
    for (final role in all) {
      if (role.id == id) return role;
    }
    return null;
  }
}
