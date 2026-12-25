import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../widgets/admin_widgets.dart';
import 'admin_sections.dart';
import 'admin_toolbar.dart';
import 'dashboard_home.dart';
import 'donations_page.dart';
import 'forum_page.dart';
import 'medicines_page.dart';
import 'orders_page.dart';
import 'pharmacies_page.dart';
import 'reviews_page.dart';
import 'settings_page.dart';
import 'support_pages.dart';
import 'users_page.dart';
import 'videos_page.dart';

/// The system administrator's dashboard.
class PlatformAdminOverviewScreen extends StatelessWidget {
  const PlatformAdminOverviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final manage = context.tr('الإدارة', 'Management');
    final monitor = context.tr('المتابعة', 'Monitoring');
    final community = context.tr('التواصل والمحتوى', 'Community');
    final system = context.tr('النظام', 'System');

    AdminTab tab(AdminSection section) => switch (section) {
      AdminSection.overview => AdminTab(
        label: context.tr('نظرة عامة', 'Overview'),
        icon: Icons.dashboard_outlined,
        group: manage,
        body: const PlatformAdminDashboardHome(),
      ),
      AdminSection.users => AdminTab(
        label: context.tr('المستخدمون', 'Users'),
        icon: Icons.people_outline_rounded,
        group: manage,
        body: _Searchable(section, (key) => AdminUsersPage(key: key)),
      ),
      AdminSection.pharmacies => AdminTab(
        label: context.tr('الصيدليات', 'Pharmacies'),
        icon: Icons.local_pharmacy_outlined,
        group: manage,
        body: _Searchable(section, (key) => AdminPharmaciesPage(key: key)),
      ),
      AdminSection.medicines => AdminTab(
        label: context.tr('الأدوية', 'Medicines'),
        icon: Icons.medication_outlined,
        group: manage,
        body: _Searchable(section, (key) => AdminMedicinesPage(key: key)),
      ),
      AdminSection.orders => AdminTab(
        label: context.tr('الطلبات', 'Orders'),
        icon: Icons.receipt_long_outlined,
        group: monitor,
        body: const AdminOrdersPage(),
      ),
      AdminSection.reports => AdminTab(
        label: context.tr('التقارير', 'Reports'),
        icon: Icons.bar_chart_rounded,
        group: monitor,
        body: const ReportsView(platform: true),
      ),
      AdminSection.donations => AdminTab(
        label: context.tr('التبرعات', 'Donations'),
        icon: Icons.volunteer_activism_outlined,
        group: monitor,
        body: const AdminDonationsPage(),
      ),
      AdminSection.reviews => AdminTab(
        label: context.tr('التقييمات', 'Reviews'),
        icon: Icons.reviews_outlined,
        group: monitor,
        body: const AdminReviewsPage(),
      ),
      AdminSection.verification => AdminTab(
        label: context.tr('طلبات الانضمام', 'Applications'),
        icon: Icons.verified_outlined,
        group: community,
        body: const AdminVerificationPage(),
      ),
      AdminSection.complaints => AdminTab(
        label: context.tr('الشكاوى', 'Complaints'),
        icon: Icons.support_agent_rounded,
        group: community,
        body: const AdminComplaintsPage(),
      ),
      AdminSection.announcements => AdminTab(
        label: context.tr('الإعلانات', 'Announcements'),
        icon: Icons.campaign_outlined,
        group: community,
        body: const AdminAnnouncementsPage(),
      ),
      AdminSection.videos => AdminTab(
        label: context.tr('الفيديوهات', 'Videos'),
        icon: Icons.video_library_outlined,
        group: community,
        body: const AdminVideosPage(),
      ),
      AdminSection.forum => AdminTab(
        label: context.tr('منتدى الصحة', 'Health forum'),
        icon: Icons.forum_outlined,
        group: community,
        body: const AdminForumPage(),
      ),
      AdminSection.auditLog => AdminTab(
        label: context.tr('سجل النشاط', 'Activity log'),
        icon: Icons.history_rounded,
        group: system,
        body: const AdminAuditLogPage(),
      ),
      AdminSection.settings => AdminTab(
        label: context.tr('الإعدادات', 'Settings'),
        icon: Icons.settings_outlined,
        group: system,
        body: const AdminSettingsPage(),
      ),
    };

    return AdminScaffold(
      title: context.tr('لوحة مدير النظام', 'Administration dashboard'),
      roles: const {'platform_admin'},
      actions: const [AdminSearchButton(), AdminAlertsButton()],
      tabs: [for (final section in AdminSection.values) tab(section)],
    );
  }
}

/// Rebuilds a page when the top bar's search sends it new text.
class _Searchable extends StatelessWidget {
  const _Searchable(this.section, this.page);

  final AdminSection section;
  final Widget Function(Key key) page;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: searchRequests(section),
    builder: (context, request, _) => page(ValueKey('$section-$request')),
  );
}
