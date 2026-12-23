import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The platform dashboard's sections, in the order of its tabs.
enum AdminSection {
  overview,
  users,
  pharmacies,
  medicines,
  orders,
  reports,
  donations,
  reviews,
  verification,
  complaints,
  announcements,
  videos,
  forum,
  auditLog,
  settings,
}

final _requestedSearch = <AdminSection, String>{};
final _searchRequests = {
  for (final section in AdminSection.values) section: ValueNotifier(0),
};

/// Changes each time a search is sent to [section], so that a page which is
/// already open can be rebuilt with it.
ValueListenable<int> searchRequests(AdminSection section) =>
    _searchRequests[section]!;

/// Moves the dashboard to [section]; [search] fills that page's search box.
void openAdminSection(
  BuildContext context,
  AdminSection section, {
  String? search,
}) {
  if (search != null) {
    _requestedSearch[section] = search;
    _searchRequests[section]!.value++;
  }
  DefaultTabController.of(context)
      .animateTo(section.index, duration: Duration.zero);
}

/// The search asked for when [section] was opened, handed out once.
String takeRequestedSearch(AdminSection section) =>
    _requestedSearch.remove(section) ?? '';
