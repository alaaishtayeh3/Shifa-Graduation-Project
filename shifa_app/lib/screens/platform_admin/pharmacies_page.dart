import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../l10n/app_locale.dart';
import '../../models/admin_models.dart';
import '../../models/pharmacy_profile.dart';
import '../../services/admin_api.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin/admin_ui.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/form_dialog.dart';
import 'admin_sections.dart';

typedef _Data = ({
  List<AdminPharmacy> pharmacies,

  /// Public details (phone, address, coordinates, rating) by pharmacy id.
  Map<int, PharmacyProfile> profiles,
});

Future<_Data> _load() async {
  final pharmacies = await PlatformAdminApi.pharmacies();
  // The page still works without the public details.
  final profiles = await PharmaciesApi.list().then<Map<int, PharmacyProfile>>(
    (list) => {for (final p in list) p.id: p},
    onError: (_) => <int, PharmacyProfile>{},
  );
  return (pharmacies: pharmacies, profiles: profiles);
}

class AdminPharmaciesPage extends StatefulWidget {
  const AdminPharmaciesPage({super.key, this.loadTiles = true});

  /// False in tests, which cannot download map images.
  final bool loadTiles;

  @override
  State<AdminPharmaciesPage> createState() => _AdminPharmaciesPageState();
}

class _AdminPharmaciesPageState extends State<AdminPharmaciesPage> {
  int _version = 0;
  String _manager = '';
  String _area = '';
  bool _map = false;
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(
      text: takeRequestedSearch(AdminSection.pharmacies),
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() => setState(() => _version++);

  /// Only unassigned patient accounts can become pharmacy managers.
  Future<AdminUser?> _pickUser({String? title}) async {
    List<AdminUser> users;
    try {
      users = await PlatformAdminApi.users();
    } catch (error) {
      if (mounted) showError(context, error);
      return null;
    }
    if (!mounted) return null;
    return showDialog<AdminUser>(
      context: context,
      builder: (_) => _UserPicker(
        title: title ?? context.tr('اختر المستخدم', 'Choose a user'),
        users: users.where((u) => u.role == 'patient').toList(),
      ),
    );
  }

  Future<void> _assign(AdminPharmacy pharmacy) async {
    final user = await _pickUser(
      title: context.tr('مدير ${pharmacy.name}', 'Manager of ${pharmacy.name}'),
    );
    if (user == null || !mounted) return;
    try {
      await PlatformAdminApi.assignAdmin(pharmacy.id, user.id);
      if (!mounted) return;
      showMessage(
        context,
        context.tr(
          'تم تعيين مدير الصيدلية.',
          'The pharmacy manager was assigned.',
        ),
      );
      _reload();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _removeManager(AdminPharmacy pharmacy) async {
    final ok = await confirmAction(
      context,
      title: context.tr('إزالة مدير الصيدلية', 'Remove pharmacy manager'),
      message: context.tr(
        'ستصبح الصيدلية بلا مدير، وسيعود حساب المدير إلى مريض.',
        'The pharmacy will have no manager, and the manager account will return to Patient.',
      ),
      confirmLabel: context.tr('إزالة', 'Remove'),
    );
    if (!ok || !mounted) return;
    try {
      await PlatformAdminApi.removeAdmin(pharmacy.id);
      if (!mounted) return;
      showMessage(
        context,
        context.tr('تمت إزالة المدير.', 'The manager was removed.'),
      );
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

  Future<void> _edit(AdminPharmacy pharmacy, PharmacyProfile? profile) async {
    final saved = await showFormDialog(
      context,
      title: context.tr('تعديل بيانات الصيدلية', 'Edit pharmacy'),
      submitLabel: context.tr('حفظ', 'Save'),
      fields: [
        FieldSpec(
          'name',
          context.tr('اسم الصيدلية', 'Pharmacy name'),
          initial: pharmacy.name,
        ),
        FieldSpec(
          'area',
          context.tr('المنطقة', 'Area'),
          initial: pharmacy.area,
        ),
        FieldSpec(
          'address',
          context.tr('العنوان', 'Address'),
          initial: pharmacy.address ?? profile?.address ?? '',
          required: false,
        ),
        FieldSpec(
          'phone',
          context.tr('الهاتف', 'Phone'),
          initial: pharmacy.phone ?? profile?.phone ?? '',
          required: false,
          keyboard: TextInputType.phone,
          leftToRight: true,
        ),
      ],
      onSubmit: (values) => PlatformAdminApi.updatePharmacy(
        pharmacy.id,
        name: values['name']!,
        area: values['area']!,
        address: values['address']!,
        phone: values['phone']!,
      ),
    );
    if (saved && mounted) {
      showMessage(context, context.tr('حُفظت التعديلات.', 'Changes saved.'));
      _reload();
    }
  }

  Future<void> _suspend(AdminPharmacy pharmacy) async {
    final suspend = !pharmacy.suspended;
    final ok = await confirmAction(
      context,
      title: suspend
          ? context.tr('إيقاف الصيدلية', 'Suspend pharmacy')
          : context.tr('إعادة تفعيل الصيدلية', 'Restore pharmacy'),
      message: suspend
          ? context.tr(
              'ستختفي «${pharmacy.name}» عن المرضى ولن تستقبل طلبات جديدة. طلباتها الحالية تبقى.',
              '"${pharmacy.name}" will be hidden from patients and take no new orders. Current orders stay.',
            )
          : context.tr(
              'ستظهر «${pharmacy.name}» للمرضى من جديد.',
              'Patients will see "${pharmacy.name}" again.',
            ),
      confirmLabel: suspend
          ? context.tr('إيقاف', 'Suspend')
          : context.tr('تفعيل', 'Restore'),
    );
    if (!ok || !mounted) return;
    try {
      await PlatformAdminApi.setPharmacySuspended(pharmacy.id, suspend);
      if (mounted) _reload();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  void _details(
    AdminPharmacy pharmacy,
    PharmacyProfile? profile,
  ) => showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(pharmacy.name),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DetailRow(context.tr('المنطقة', 'Area'), pharmacy.area),
            DetailRow(
              context.tr('العنوان', 'Address'),
              pharmacy.address ?? profile?.address ?? '',
            ),
            DetailRow(
              context.tr('الهاتف', 'Phone'),
              switch (pharmacy.phone ?? profile?.phone) {
                null => '',
                final phone => leftToRight(phone),
              },
            ),
            if (pharmacy.licenseNumber != null)
              DetailRow(
                context.tr('رقم الرخصة', 'Licence no.'),
                pharmacy.licenseNumber!,
              ),
            if (pharmacy.suspended)
              DetailRow(
                context.tr('الحالة', 'Status'),
                context.tr('موقوفة', 'Suspended'),
              ),
            DetailRow(
              context.tr('التقييم', 'Rating'),
              profile?.averageRating == null
                  ? ''
                  : '${profile!.averageRating!.toStringAsFixed(1)} (${profile.ratingCount})',
            ),
            DetailRow(
              context.tr('التوصيل', 'Delivery'),
              profile == null
                  ? ''
                  : profile.deliveryAvailable
                  ? context.tr('متاح', 'Offered')
                  : context.tr('غير متاح', 'Not offered'),
            ),
            DetailRow(
              context.tr('المدير', 'Manager'),
              pharmacy.adminName == null
                  ? ''
                  : '${pharmacy.adminName} (${pharmacy.adminEmail})',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(dialog).pop();
            _edit(pharmacy, profile);
          },
          child: Text(context.tr('تعديل', 'Edit')),
        ),
        TextButton(
          onPressed: () {
            Navigator.of(dialog).pop();
            _suspend(pharmacy);
          },
          child: Text(
            pharmacy.suspended
                ? context.tr('تفعيل', 'Restore')
                : context.tr('إيقاف', 'Suspend'),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialog).pop(),
          child: Text(context.tr('إغلاق', 'Close')),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => AsyncSection<_Data>(
    key: ValueKey('pharmacies$_version'),
    load: _load,
    builder: (context, data, _) => _body(context, data),
  );

  Widget _body(BuildContext context, _Data data) {
    final all = data.pharmacies;
    final query = searchKey(_search.text);
    final areas = {for (final p in all) p.area}.toList()..sort();
    final shown = all
        .where(
          (p) =>
              (_area.isEmpty || p.area == _area) &&
              (_manager.isEmpty ||
                  (_manager == 'yes') == (p.adminUserId != null)) &&
              (query.isEmpty ||
                  searchKey(p.name).contains(query) ||
                  searchKey(p.adminName ?? '').contains(query)),
        )
        .toList();
    final managed = all.where((p) => p.adminUserId != null).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminPageHeader(
          title: context.tr('الصيدليات', 'Pharmacies'),
          subtitle: context.tr(
            'أنشئ الصيدليات وعيّن لكل واحدة مديرًا يدير مخزونها وطلباتها.',
            'Create pharmacies and give each a manager who runs its stock and orders.',
          ),
          actions: [
            ExportButton(
              fileName: 'shifa-pharmacies',
              headers: [
                'ID',
                context.tr('الاسم', 'Name'),
                context.tr('المنطقة', 'Area'),
                context.tr('الهاتف', 'Phone'),
                context.tr('المدير', 'Manager'),
                context.tr('بريد المدير', 'Manager email'),
              ],
              rows: () => [
                for (final p in shown)
                  [
                    p.id,
                    p.name,
                    p.area,
                    data.profiles[p.id]?.phone,
                    p.adminName,
                    p.adminEmail,
                  ],
              ],
            ),
            FilledButton.icon(
              onPressed: _create,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(context.tr('صيدلية جديدة', 'New')),
            ),
          ],
        ),
        if (all.isEmpty)
          EmptyState(
            icon: Icons.local_pharmacy_outlined,
            title: context.tr(
              'لا توجد صيدليات مسجلة بعد.',
              'No pharmacies have been added yet.',
            ),
            message: context.tr(
              'أنشئ صيدلية وعيّن لها مديرًا للبدء.',
              'Create a pharmacy and assign its manager to get started.',
            ),
            actionLabel: context.tr('إنشاء صيدلية', 'Create pharmacy'),
            onAction: _create,
          )
        else ...[
          AdminTileGrid(
            children: [
              StatTile(
                label: context.tr('كل الصيدليات', 'All pharmacies'),
                value: '${all.length}',
                icon: Icons.local_pharmacy_outlined,
                onTap: () => setState(() => _manager = ''),
              ),
              StatTile(
                label: context.tr('لها مدير', 'With a manager'),
                value: '$managed',
                icon: Icons.verified_user_outlined,
                color: ShifaColors.success,
                onTap: () => setState(() => _manager = 'yes'),
              ),
              StatTile(
                label: context.tr('تنتظر مديرًا', 'Waiting for a manager'),
                value: '${all.length - managed}',
                icon: Icons.person_off_outlined,
                color: ShifaColors.warning,
                onTap: () => setState(() => _manager = 'no'),
              ),
              StatTile(
                label: context.tr('المناطق', 'Areas'),
                value: '${areas.length}',
                icon: Icons.place_outlined,
                color: ShifaColors.info,
              ),
            ],
          ),
          AdminSearchField(
            controller: _search,
            hint: context.tr(
              'ابحث باسم الصيدلية أو المدير',
              'Search by pharmacy or manager',
            ),
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: ShifaSpacing.sm),
          Wrap(
            spacing: ShifaSpacing.md,
            runSpacing: ShifaSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilterChips<String>(
                options: {
                  '': context.tr('الكل', 'All'),
                  'yes': context.tr('مع مدير', 'Managed'),
                  'no': context.tr('بدون مدير', 'Unmanaged'),
                },
                selected: _manager,
                onSelected: (value) => setState(() => _manager = value),
              ),
              if (areas.length > 1)
                DropdownButton<String>(
                  value: _area,
                  items: [
                    DropdownMenuItem(
                      value: '',
                      child: Text(context.tr('كل المناطق', 'All areas')),
                    ),
                    for (final area in areas)
                      DropdownMenuItem(value: area, child: Text(area)),
                  ],
                  onChanged: (value) => setState(() => _area = value ?? ''),
                ),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: false,
                    icon: const Icon(Icons.table_rows_outlined, size: 17),
                    label: Text(context.tr('قائمة', 'List')),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: const Icon(Icons.map_outlined, size: 17),
                    label: Text(context.tr('خريطة', 'Map')),
                  ),
                ],
                selected: {_map},
                onSelectionChanged: (value) =>
                    setState(() => _map = value.first),
              ),
            ],
          ),
          const SizedBox(height: ShifaSpacing.sm),
          if (shown.isEmpty)
            EmptyState(
              icon: Icons.search_off_rounded,
              title: context.tr('لا توجد صيدليات مطابقة.', 'No matches.'),
              actionLabel: context.tr('مسح التصفية', 'Clear filters'),
              onAction: () => setState(() {
                _search.clear();
                _manager = '';
                _area = '';
              }),
            )
          else if (_map)
            _mapView(context, shown, data.profiles)
          else
            _table(context, shown, data.profiles, '$_manager|$_area|$query'),
        ],
      ],
    );
  }

  Widget _table(
    BuildContext context,
    List<AdminPharmacy> rows,
    Map<int, PharmacyProfile> profiles,
    String filterKey,
  ) => AdminTable<AdminPharmacy>(
    key: ValueKey(filterKey),
    rows: rows,
    onTap: (p) => _details(p, profiles[p.id]),
    columns: [
      AdminColumn(
        context.tr('الصيدلية', 'Pharmacy'),
        flex: 3,
        sortBy: (p) => searchKey(p.name),
        cell: (context, p) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (p.suspended)
              Pill(
                label: context.tr('موقوفة', 'Suspended'),
                color: ShifaColors.error,
              ),
            Text(
              [
                p.area,
                if (profiles[p.id]?.phone case final phone?) leftToRight(phone),
              ].join(' · '),
              style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
      AdminColumn(
        context.tr('المدير', 'Manager'),
        flex: 4,
        sortBy: (p) => searchKey(p.adminName ?? ''),
        cell: (context, p) => p.adminName == null
            ? Pill(
                label: context.tr('بلا مدير', 'No manager'),
                color: ShifaColors.warning,
                icon: Icons.person_off_outlined,
              )
            : Text(
                context.tr(
                  'المدير: ${p.adminName} (${p.adminEmail})',
                  'Manager: ${p.adminName} (${p.adminEmail})',
                ),
                style: const TextStyle(fontSize: 12.5),
              ),
      ),
      AdminColumn(
        '',
        flex: 3,
        cell: (context, p) => Wrap(
          spacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton(
              onPressed: () => _assign(p),
              child: Text(
                p.adminName == null
                    ? context.tr('تعيين مدير', 'Assign')
                    : context.tr('تغيير المدير', 'Change'),
              ),
            ),
            if (p.adminUserId != null)
              IconButton(
                tooltip: context.tr('إزالة المدير', 'Remove manager'),
                onPressed: () => _removeManager(p),
                icon: const Icon(Icons.person_remove_alt_1_rounded),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _mapView(
    BuildContext context,
    List<AdminPharmacy> rows,
    Map<int, PharmacyProfile> profiles,
  ) {
    final placed = [
      for (final p in rows)
        if (profiles[p.id] case final profile?
            when profile.latitude != null && profile.longitude != null)
          (p, profile, LatLng(profile.latitude!, profile.longitude!)),
    ];
    return AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr(
              'على الخريطة ${placed.length} من ${rows.length}. الأخضر لها مدير، والبني بلا مدير.',
              '${placed.length} of ${rows.length} on the map. Green is managed, brown is not.',
            ),
            style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: ShifaSpacing.xs),
          if (placed.isEmpty)
            Padding(
              padding: const EdgeInsets.all(ShifaSpacing.xl),
              child: Text(
                context.tr(
                  'لا توجد إحداثيات لهذه الصيدليات.',
                  'None of these pharmacies has coordinates.',
                ),
                textAlign: TextAlign.center,
              ),
            )
          else
            SizedBox(
              height: 460,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: FlutterMap(
                  options: MapOptions(
                    initialCameraFit: CameraFit.coordinates(
                      coordinates: [for (final (_, _, point) in placed) point],
                      padding: const EdgeInsets.all(40),
                      maxZoom: 15,
                    ),
                  ),
                  children: [
                    if (widget.loadTiles)
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.shifa_app',
                      ),
                    MarkerLayer(
                      markers: [
                        for (final (p, profile, point) in placed)
                          Marker(
                            point: point,
                            width: 34,
                            height: 34,
                            child: Tooltip(
                              message: p.name,
                              child: GestureDetector(
                                onTap: () => _details(p, profile),
                                child: Icon(
                                  Icons.location_on_rounded,
                                  size: 32,
                                  color: p.adminUserId == null
                                      ? ShifaColors.warning
                                      : ShifaColors.primary,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    SimpleAttributionLayer(
                      builder: (_) =>
                          const Text('© OpenStreetMap contributors'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A searchable list of accounts; returns the chosen one.
class _UserPicker extends StatefulWidget {
  const _UserPicker({required this.title, required this.users});

  final String title;
  final List<AdminUser> users;

  @override
  State<_UserPicker> createState() => _UserPickerState();
}

class _UserPickerState extends State<_UserPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final shown = widget.users
        .where(
          (u) =>
              searchKey(u.name).contains(_query) ||
              u.email.toLowerCase().contains(_query),
        )
        .toList();
    return SimpleDialog(
      title: Text(widget.title),
      children: [
        SizedBox(
          width: 420,
          height: 380,
          child: Column(
            children: [
              if (widget.users.length > 8)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: TextField(
                    onChanged: (text) =>
                        setState(() => _query = searchKey(text)),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search_rounded),
                      hintText: context.tr('ابحث', 'Search'),
                    ),
                  ),
                ),
              Expanded(
                child: ListView(
                  children: [
                    for (final user in shown)
                      ListTile(
                        title: Text(user.name),
                        subtitle: Text(
                          '${user.email} · ${roleLabel(context, user.role)}',
                        ),
                        onTap: () => Navigator.of(context).pop(user),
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
}

/// The "new pharmacy" form. It owns its text boxes, so they are disposed only
/// after the dialog has fully closed.
class _NewPharmacyDialog extends StatefulWidget {
  const _NewPharmacyDialog({required this.pickUser});

  final Future<AdminUser?> Function({String? title}) pickUser;

  @override
  State<_NewPharmacyDialog> createState() => _NewPharmacyDialogState();
}

class _NewPharmacyDialogState extends State<_NewPharmacyDialog> {
  final _name = TextEditingController();
  final _area = TextEditingController();
  AdminUser? _manager;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _area.dispose();
    super.dispose();
  }

  Future<void> _chooseManager() async {
    final user = await widget.pickUser();
    if (user != null && mounted) setState(() => _manager = user);
  }

  Future<void> _create() async {
    final manager = _manager;
    if (_name.text.trim().isEmpty ||
        _area.text.trim().isEmpty ||
        manager == null) {
      showMessage(
        context,
        context.tr(
          'أدخل الاسم والمنطقة واختر مديرًا من حسابات المرضى.',
          'Enter a name and area, then choose a manager from the patient accounts.',
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await PlatformAdminApi.createPharmacy(
        name: _name.text.trim(),
        area: _area.text.trim(),
        adminUserId: manager.id,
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
            label: Text(
              _manager?.name ??
                  context.tr(
                    'اختيار مدير من حسابات المرضى',
                    'Choose a manager from patient accounts',
                  ),
            ),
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
