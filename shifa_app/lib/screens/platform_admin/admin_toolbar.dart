import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/admin_models.dart';
import '../../models/medicine.dart';
import '../../services/admin_api.dart';
import '../../services/api_client.dart';
import '../../services/auth_session.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin/admin_ui.dart';
import '../../widgets/common_widgets.dart';
import 'admin_sections.dart';

typedef _Everything = ({
  List<AdminUser> users,
  List<AdminPharmacy> pharmacies,
  List<Medicine> medicines,
});

Future<_Everything> _loadEverything() async {
  final results = await Future.wait<Object>([
    PlatformAdminApi.users(),
    PlatformAdminApi.pharmacies(),
    ApiClient.fetchMedicines(),
  ]);
  return (
    users: results[0] as List<AdminUser>,
    pharmacies: results[1] as List<AdminPharmacy>,
    medicines: results[2] as List<Medicine>,
  );
}

bool get _isAdmin => AuthSession.instance.user?.role == 'platform_admin';

/// The top bar's search over users, pharmacies and medicines.
class AdminSearchButton extends StatelessWidget {
  const AdminSearchButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: context.tr('بحث شامل', 'Search everything'),
    icon: const Icon(Icons.search_rounded),
    onPressed: !_isAdmin
        ? null
        : () async {
            final choice = await showDialog<(AdminSection, String)>(
              context: context,
              builder: (_) => const _SearchDialog(),
            );
            if (choice != null && context.mounted) {
              openAdminSection(context, choice.$1, search: choice.$2);
            }
          },
  );
}

class _SearchDialog extends StatefulWidget {
  const _SearchDialog();

  @override
  State<_SearchDialog> createState() => _SearchDialogState();
}

class _SearchDialogState extends State<_SearchDialog> {
  String _query = '';

  @override
  Widget build(BuildContext context) => Dialog(
    alignment: Alignment.topCenter,
    insetPadding: const EdgeInsets.fromLTRB(16, 70, 16, 24),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560, maxHeight: 520),
      child: Padding(
        padding: const EdgeInsets.all(ShifaSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              autofocus: true,
              onChanged: (text) => setState(() => _query = searchKey(text)),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: context.tr(
                  'مستخدم، صيدلية أو دواء…',
                  'A user, pharmacy or medicine…',
                ),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: ShifaSpacing.sm),
            Flexible(
              child: SingleChildScrollView(
                child: AsyncSection<_Everything>(
                  load: _loadEverything,
                  builder: (context, data, _) => _results(context, data),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _results(BuildContext context, _Everything data) {
    if (_query.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(ShifaSpacing.lg),
        child: Text(
          context.tr('اكتب للبحث.', 'Type to search.'),
          style: TextStyle(color: ShifaColors.textSecondary),
        ),
      );
    }
    bool hit(String text) => searchKey(text).contains(_query);

    Widget row(
      IconData icon,
      String title,
      String subtitle,
      AdminSection section,
      String search,
    ) => ListTile(
      dense: true,
      leading: Icon(icon, color: ShifaColors.primary),
      title: Text(title),
      subtitle: Text(subtitle),
      onTap: () => Navigator.of(context).pop((section, search)),
    );

    final rows = [
      for (final u
          in data.users.where((u) => hit(u.name) || hit(u.email)).take(5))
        row(
          Icons.person_outline_rounded,
          u.name,
          u.email,
          AdminSection.users,
          u.email,
        ),
      for (final p in data.pharmacies.where((p) => hit(p.name)).take(5))
        row(
          Icons.local_pharmacy_outlined,
          p.name,
          p.area,
          AdminSection.pharmacies,
          p.name,
        ),
      for (final m
          in data.medicines
              .where((m) => hit(m.name) || hit(m.genericName))
              .take(5))
        row(
          Icons.medication_outlined,
          m.name,
          '${m.genericName} · ${m.strength}',
          AdminSection.medicines,
          m.name,
        ),
    ];
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(ShifaSpacing.lg),
        child: Text(context.tr('لا توجد نتائج.', 'No results.')),
      );
    }
    return Column(children: rows);
  }
}

/// The top bar's bell: what is waiting for the administrator right now.
class AdminAlertsButton extends StatefulWidget {
  const AdminAlertsButton({super.key});

  @override
  State<AdminAlertsButton> createState() => _AdminAlertsButtonState();
}

class _AdminAlertsButtonState extends State<AdminAlertsButton> {
  PlatformStats? _stats;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (!_isAdmin) return;
    try {
      final stats = await PlatformAdminApi.stats();
      if (mounted) setState(() => _stats = stats);
    } catch (_) {
      // The bell simply shows no number.
    }
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _stats?.donationsToReview ?? 0;
    final applications = _stats?.pendingApplications ?? 0;
    final complaints = _stats?.openComplaints ?? 0;
    final noPrices = _stats != null && _stats!.availableOffers == 0;
    final count = [
      waiting > 0,
      applications > 0,
      complaints > 0,
      noPrices,
    ].where((alert) => alert).length;
    return PopupMenuButton<AdminSection>(
      tooltip: context.tr('التنبيهات', 'Alerts'),
      onOpened: _refresh,
      onSelected: (section) => openAdminSection(context, section),
      itemBuilder: (context) => [
        if (waiting > 0)
          PopupMenuItem(
            value: AdminSection.donations,
            child: Text(
              context.tr(
                'تبرعات تنتظر المراجعة: $waiting',
                'Donations to review: $waiting',
              ),
            ),
          ),
        if (applications > 0)
          PopupMenuItem(
            value: AdminSection.verification,
            child: Text(
              context.tr(
                'طلبات انضمام تنتظر: $applications',
                'Applications waiting: $applications',
              ),
            ),
          ),
        if (complaints > 0)
          PopupMenuItem(
            value: AdminSection.complaints,
            child: Text(
              context.tr(
                'شكاوى غير مغلقة: $complaints',
                'Open complaints: $complaints',
              ),
            ),
          ),
        if (noPrices)
          PopupMenuItem(
            value: AdminSection.medicines,
            child: Text(
              context.tr('لا يوجد أي دواء مسعّر.', 'No medicine is priced.'),
            ),
          ),
        if (count == 0)
          PopupMenuItem(
            enabled: false,
            child: Text(context.tr('لا توجد تنبيهات.', 'No alerts.')),
          ),
      ],
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        child: const Icon(Icons.notifications_none_rounded),
      ),
    );
  }
}
