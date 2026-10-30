import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/admin_models.dart';
import '../../models/json_helpers.dart';
import '../../models/pharmacy_profile.dart';
import '../../services/admin_api.dart';
import '../../services/auth_session.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin_widgets.dart';
import '../../widgets/common_widgets.dart';

/// The system administrator's dashboard.
class PlatformAdminOverviewScreen extends StatelessWidget {
  const PlatformAdminOverviewScreen({super.key});

  @override
  Widget build(BuildContext context) => AdminScaffold(
    title: context.tr('لوحة مدير النظام', 'Administration dashboard'),
    roles: const {'platform_admin'},
    tabs: [
      AdminTab(label: context.tr('نظرة عامة', 'Overview'), icon: Icons.dashboard_outlined, body: const _OverviewTab()),
      AdminTab(label: context.tr('المستخدمون', 'Users'), icon: Icons.people_outline_rounded, body: const _UsersTab()),
      AdminTab(label: context.tr('الصيدليات', 'Pharmacies'), icon: Icons.local_pharmacy_outlined, body: const _PharmaciesTab()),
      AdminTab(label: context.tr('التقارير', 'Reports'), icon: Icons.bar_chart_rounded, body: const ReportsView(platform: true)),
      AdminTab(label: context.tr('التبرعات', 'Donations'), icon: Icons.volunteer_activism_outlined, body: const DonationReviewView()),
      AdminTab(label: context.tr('التقييمات', 'Reviews'), icon: Icons.reviews_outlined, body: const _ReviewsTab()),
    ],
  );
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab();

  @override
  Widget build(BuildContext context) => AsyncSection<PlatformStats>(
    load: PlatformAdminApi.stats,
    builder: (context, stats, reload) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('نظرة عامة على المنصة', 'Platform overview'),
          subtitle: context.tr('الأرقام الحالية لكل المنصة.', 'The current numbers for the whole platform.'),
          trailing: IconButton(tooltip: context.tr('تحديث', 'Refresh'), onPressed: reload, icon: const Icon(Icons.refresh_rounded)),
        ),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            KpiCard(label: context.tr('المستخدمون', 'Users'), value: '${stats.users}', icon: Icons.people_outline_rounded),
            KpiCard(label: context.tr('الصيدليات', 'Pharmacies'), value: '${stats.pharmacies}', icon: Icons.local_pharmacy_outlined),
            KpiCard(label: context.tr('أدوية في الكتالوج', 'Catalog medicines'), value: '${stats.medicines}', icon: Icons.medication_outlined),
            KpiCard(label: context.tr('عروض متوفرة', 'Available offers'), value: '${stats.availableOffers}', icon: Icons.sell_outlined),
            KpiCard(label: context.tr('كل الطلبات', 'All orders'), value: '${stats.orders}', icon: Icons.receipt_long_outlined),
            KpiCard(
              label: context.tr('تبرعات للمراجعة', 'Donations to review'),
              value: '${stats.donationsToReview}',
              icon: Icons.volunteer_activism_outlined,
              color: stats.donationsToReview > 0 ? const Color(0xFF9B5727) : shifaDeepGreen,
            ),
            KpiCard(label: context.tr('التقييمات', 'Reviews'), value: '${stats.ratings}', icon: Icons.star_outline_rounded),
          ],
        ),
      ],
    ),
  );
}

class _UsersTab extends StatefulWidget {
  const _UsersTab();

  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  int _version = 0;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _changeRole(AdminUser user, String role) async {
    if (role == user.role) return;
    final ok = await confirmAction(
      context,
      title: context.tr('تغيير نوع الحساب', 'Change account type'),
      message: context.tr(
        'تغيير ${user.name} إلى «${roleLabel(context, role)}»؟ يسري التغيير فورًا.',
        'Change ${user.name} to "${roleLabel(context, role)}"? It takes effect immediately.',
      ),
      confirmLabel: context.tr('تغيير', 'Change'),
    );
    if (!ok || !mounted) return;
    try {
      await PlatformAdminApi.setRole(user.id, role);
      if (mounted) setState(() => _version++);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = int.tryParse(AuthSession.instance.user?.id ?? '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('المستخدمون', 'Users'),
          subtitle: context.tr(
            'لتعيين مدير صيدلية استخدم تبويب «الصيدليات».',
            'To make someone a pharmacy manager, use the "Pharmacies" tab.',
          ),
        ),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: context.tr('ابحث بالاسم أو البريد', 'Search by name or email'),
            border: const OutlineInputBorder(),
            filled: true,
            fillColor: Colors.white,
          ),
        ),
        const SizedBox(height: 14),
        AsyncSection<List<AdminUser>>(
          key: ValueKey('users$_version'),
          load: PlatformAdminApi.users,
          builder: (context, users, _) {
            final query = _search.text.trim().toLowerCase();
            final shown = users.where((u) => query.isEmpty || u.name.toLowerCase().contains(query) || u.email.toLowerCase().contains(query));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final user in shown)
                  SectionCard(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(user.name, style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w700)),
                              Text(user.email, style: const TextStyle(color: shifaMuted, fontSize: 12.5)),
                            ],
                          ),
                        ),
                        DropdownButton<String>(
                          value: user.role,
                          underline: const SizedBox.shrink(),
                          // You cannot remove your own admin role, so it is locked.
                          onChanged: user.id == me ? null : (role) => role == null ? null : _changeRole(user, role),
                          items: [
                            for (final role in const ['patient', 'pharmacy_admin', 'platform_admin'])
                              DropdownMenuItem(value: role, child: Text(roleLabel(context, role))),
                          ],
                        ),
                      ],
                    ),
                  ),
                if (users.isEmpty) Text(context.tr('لا يوجد مستخدمون.', 'No users.'), style: const TextStyle(color: shifaMuted)),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _PharmaciesTab extends StatefulWidget {
  const _PharmaciesTab();

  @override
  State<_PharmaciesTab> createState() => _PharmaciesTabState();
}

class _PharmaciesTabState extends State<_PharmaciesTab> {
  int _version = 0;

  void _reload() => setState(() => _version++);

  /// Lets the administrator pick a user who becomes (or stays) the pharmacy's manager.
  Future<int?> _pickUser({String? title}) async {
    List<AdminUser> users;
    try {
      users = await PlatformAdminApi.users();
    } catch (error) {
      if (mounted) showError(context, error);
      return null;
    }
    if (!mounted) return null;
    return showDialog<int>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(title ?? dialogContext.tr('اختر المستخدم', 'Choose a user')),
        children: [
          SizedBox(
            width: 420,
            height: 360,
            child: ListView(
              children: [
                for (final user in users.where((u) => u.role != 'platform_admin'))
                  ListTile(
                    title: Text(user.name),
                    subtitle: Text('${user.email} · ${roleLabel(dialogContext, user.role)}'),
                    onTap: () => Navigator.of(dialogContext).pop(user.id),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _assign(AdminPharmacy pharmacy) async {
    final userId = await _pickUser(title: context.tr('مدير ${pharmacy.name}', 'Manager of ${pharmacy.name}'));
    if (userId == null || !mounted) return;
    try {
      await PlatformAdminApi.assignAdmin(pharmacy.id, userId);
      if (!mounted) return;
      showMessage(context, context.tr('تم تعيين مدير الصيدلية.', 'The pharmacy manager was assigned.'));
      _reload();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _create() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => _NewPharmacyDialog(pickUser: _pickUser),
    );
    if (created == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PageHeading(
        title: context.tr('الصيدليات', 'Pharmacies'),
        subtitle: context.tr(
          'أنشئ الصيدليات وعيّن لكل واحدة مديرًا يدير مخزونها وطلباتها.',
          'Create pharmacies and give each a manager who runs its stock and orders.',
        ),
        trailing: FilledButton.icon(onPressed: _create, icon: const Icon(Icons.add_rounded), label: Text(context.tr('صيدلية جديدة', 'New'))),
      ),
      AsyncSection<List<AdminPharmacy>>(
        key: ValueKey('pharmacies$_version'),
        load: PlatformAdminApi.pharmacies,
        builder: (context, pharmacies, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final p in pharmacies)
              SectionCard(
                margin: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    const Icon(Icons.local_pharmacy_outlined, color: shifaGreen),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${p.name} · ${p.area}', style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w700)),
                          Text(
                            p.adminName == null
                                ? context.tr('بلا مدير', 'No manager')
                                : context.tr('المدير: ${p.adminName} (${p.adminEmail})', 'Manager: ${p.adminName} (${p.adminEmail})'),
                            style: TextStyle(color: p.adminName == null ? const Color(0xFF9B5727) : shifaMuted, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => _assign(p),
                      child: Text(p.adminName == null ? context.tr('تعيين مدير', 'Assign') : context.tr('تغيير المدير', 'Change')),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

/// The "new pharmacy" form. It owns its text boxes, so they are disposed only after the
/// dialog has fully closed.
class _NewPharmacyDialog extends StatefulWidget {
  const _NewPharmacyDialog({required this.pickUser});

  /// Lets the administrator choose a user; returns the user's id or null.
  final Future<int?> Function({String? title}) pickUser;

  @override
  State<_NewPharmacyDialog> createState() => _NewPharmacyDialogState();
}

class _NewPharmacyDialogState extends State<_NewPharmacyDialog> {
  final _name = TextEditingController();
  final _area = TextEditingController();
  int? _adminId;
  String? _adminLabel;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _area.dispose();
    super.dispose();
  }

  Future<void> _chooseManager() async {
    final id = await widget.pickUser();
    if (id == null || !mounted) return;
    try {
      final users = await PlatformAdminApi.users();
      final user = users.firstWhere((u) => u.id == id);
      if (mounted) {
        setState(() {
          _adminId = id;
          _adminLabel = user.name;
        });
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _create() async {
    if (_name.text.trim().isEmpty || _area.text.trim().isEmpty) {
      showMessage(context, context.tr('أدخل الاسم والمنطقة.', 'Enter the name and the area.'));
      return;
    }
    setState(() => _saving = true);
    try {
      await PlatformAdminApi.createPharmacy(
        name: _name.text.trim(),
        area: _area.text.trim(),
        adminUserId: _adminId,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showError(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('صيدلية جديدة', 'New pharmacy')),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            decoration: InputDecoration(
              labelText: context.tr('اسم الصيدلية', 'Pharmacy name'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _area,
            decoration: InputDecoration(
              labelText: context.tr('المنطقة', 'Area'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _chooseManager,
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: Text(_adminLabel ?? context.tr('تعيين مدير (اختياري)', 'Assign a manager (optional)')),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(false),
        child: Text(context.tr('تراجع', 'Cancel')),
      ),
      FilledButton(
        onPressed: _saving ? null : _create,
        child: Text(context.tr('إنشاء', 'Create')),
      ),
    ],
  );
}

/// Pick a pharmacy, read its reviews and remove abusive ones.
class _ReviewsTab extends StatefulWidget {
  const _ReviewsTab();

  @override
  State<_ReviewsTab> createState() => _ReviewsTabState();
}

class _ReviewsTabState extends State<_ReviewsTab> {
  int? _pharmacyId;
  int _version = 0;

  Future<void> _delete(PharmacyReview review) async {
    final ok = await confirmAction(
      context,
      title: context.tr('حذف التقييم', 'Delete the review'),
      message: context.tr('حذف هذا التقييم نهائيًا؟', 'Delete this review permanently?'),
      confirmLabel: context.tr('حذف', 'Delete'),
    );
    if (!ok || !mounted) return;
    try {
      await PlatformAdminApi.deleteRating(review.id);
      if (mounted) setState(() => _version++);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PageHeading(
        title: context.tr('مراجعة التقييمات', 'Review moderation'),
        subtitle: context.tr('احذف التقييمات المسيئة أو المزيفة.', 'Remove abusive or fake reviews.'),
      ),
      AsyncSection<List<AdminPharmacy>>(
        load: PlatformAdminApi.pharmacies,
        builder: (context, pharmacies, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<int>(
              initialValue: _pharmacyId,
              decoration: InputDecoration(labelText: context.tr('اختر صيدلية', 'Choose a pharmacy'), border: const OutlineInputBorder()),
              items: [for (final p in pharmacies) DropdownMenuItem(value: p.id, child: Text('${p.name} · ${p.area}'))],
              onChanged: (value) => setState(() {
                _pharmacyId = value;
                _version++;
              }),
            ),
            const SizedBox(height: 14),
            if (_pharmacyId != null)
              AsyncSection<PharmacyReviews>(
                key: ValueKey('reviews$_pharmacyId$_version'),
                load: () => PharmaciesApi.reviews(_pharmacyId!, limit: 100),
                builder: (context, data, _) {
                  if (data.reviews.isEmpty) {
                    return Text(context.tr('لا توجد تقييمات لهذه الصيدلية.', 'This pharmacy has no reviews.'), style: const TextStyle(color: shifaMuted));
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final review in data.reviews)
                        SectionCard(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        StarRating(stars: review.stars.toDouble(), size: 16),
                                        const SizedBox(width: 8),
                                        Text('${review.reviewer} · ${formatDate(review.createdAt)}', style: const TextStyle(color: shifaMuted, fontSize: 12)),
                                      ],
                                    ),
                                    if (review.comment != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(review.comment!)),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: context.tr('حذف', 'Delete'),
                                onPressed: () => _delete(review),
                                icon: const Icon(Icons.delete_outline_rounded),
                                color: const Color(0xFFB3463A),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    ],
  );
}
