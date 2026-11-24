import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/pharmacy_profile.dart';
import '../../services/admin_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../patient/pharmacy_detail_screen.dart' show dayName;

/// Edit the pharmacy's details, opening hours and delivery zones.
class PharmacyProfileTab extends StatelessWidget {
  const PharmacyProfileTab({super.key});

  @override
  Widget build(BuildContext context) => AsyncSection<PharmacyProfile>(
    load: PharmacyAdminApi.profile,
    builder: (context, profile, reload) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('بيانات الصيدلية', 'Pharmacy details'),
          subtitle: context.tr(
            'يرى المرضى هذه المعلومات في دليل الصيدليات.',
            'Patients see this information in the pharmacy directory.',
          ),
        ),
        _DetailsCard(profile: profile, onSaved: reload),
        _HoursCard(profile: profile, onSaved: reload),
        _ZonesCard(profile: profile, onSaved: reload),
      ],
    ),
  );
}

class _DetailsCard extends StatefulWidget {
  const _DetailsCard({required this.profile, required this.onSaved});

  final PharmacyProfile profile;
  final Future<void> Function() onSaved;

  @override
  State<_DetailsCard> createState() => _DetailsCardState();
}

class _DetailsCardState extends State<_DetailsCard> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.profile.name,
  );
  late final TextEditingController _area = TextEditingController(
    text: widget.profile.area,
  );
  late final TextEditingController _address = TextEditingController(
    text: widget.profile.address ?? '',
  );
  late final TextEditingController _phone = TextEditingController(
    text: widget.profile.phone ?? '',
  );
  late final TextEditingController _lat = TextEditingController(
    text: widget.profile.latitude?.toString() ?? '',
  );
  late final TextEditingController _lng = TextEditingController(
    text: widget.profile.longitude?.toString() ?? '',
  );
  late bool _delivery = widget.profile.deliveryAvailable;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _area, _address, _phone, _lat, _lng]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_formKey.currentState?.validate() != true || _saving) return;
    setState(() => _saving = true);
    final lat = double.tryParse(_lat.text.trim());
    final lng = double.tryParse(_lng.text.trim());
    try {
      await PharmacyAdminApi.updateProfile({
        'name': _name.text.trim(),
        'area': _area.text.trim(),
        'address': _address.text.trim().isEmpty ? null : _address.text.trim(),
        'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        'latitude': lat,
        'longitude': lng,
        'deliveryAvailable': _delivery,
      });
      if (!mounted) return;
      showMessage(
        context,
        context.tr('تم حفظ بيانات الصيدلية.', 'Pharmacy details saved.'),
      );
      await widget.onSaved();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(String? v) => v == null || v.trim().isEmpty
      ? context.tr('هذا الحقل مطلوب', 'This field is required')
      : null;

  String? _coordinate(String? v, {required double limit}) {
    final text = v?.trim() ?? '';
    if (text.isEmpty) return null;
    final n = double.tryParse(text);
    return n == null || n.abs() > limit
        ? context.tr('قيمة غير صحيحة.', 'Invalid value.')
        : null;
  }

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('المعلومات الأساسية', 'Basic information'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: ShifaColors.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: ShifaSpacing.md),
          TextFormField(
            controller: _name,
            decoration: InputDecoration(
              labelText: context.tr('اسم الصيدلية', 'Pharmacy name'),
              border: const OutlineInputBorder(),
            ),
            validator: _required,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _area,
            decoration: InputDecoration(
              labelText: context.tr('المنطقة', 'Area'),
              border: const OutlineInputBorder(),
            ),
            validator: _required,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _address,
            decoration: InputDecoration(
              labelText: context.tr('العنوان', 'Address'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: context.tr('الهاتف', 'Phone'),
              border: const OutlineInputBorder(),
            ),
            validator: (v) {
              final text = v?.trim() ?? '';
              if (text.isEmpty) return null;
              return RegExp(r'^\+?[0-9 \-]{6,20}$').hasMatch(text)
                  ? null
                  : context.tr(
                      'أرقام فقط (6 إلى 20)، يمكن البدء بـ +',
                      'Digits only (6 to 20), may start with +',
                    );
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _lat,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: InputDecoration(
                    labelText: context.tr('خط العرض', 'Latitude'),
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) => _coordinate(v, limit: 90),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _lng,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: InputDecoration(
                    labelText: context.tr('خط الطول', 'Longitude'),
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) {
                    final result = _coordinate(v, limit: 180);
                    if (result != null) return result;
                    final latEmpty = _lat.text.trim().isEmpty;
                    final lngEmpty = (v ?? '').trim().isEmpty;
                    return latEmpty != lngEmpty
                        ? context.tr(
                            'أدخل خطي العرض والطول معًا.',
                            'Enter latitude and longitude together.',
                          )
                        : null;
                  },
                ),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _delivery,
            onChanged: (value) => setState(() => _delivery = value),
            title: Text(context.tr('تقدّم خدمة التوصيل', 'Offers delivery')),
            subtitle: Text(
              context.tr(
                'يلزم أيضًا تحديد مناطق التوصيل أدناه.',
                'You also need to set the delivery zones below.',
              ),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(context.tr('حفظ المعلومات', 'Save details')),
            ),
          ),
        ],
      ),
    ),
  );
}

class _HoursCard extends StatefulWidget {
  const _HoursCard({required this.profile, required this.onSaved});

  final PharmacyProfile profile;
  final Future<void> Function() onSaved;

  @override
  State<_HoursCard> createState() => _HoursCardState();
}

class _HoursCardState extends State<_HoursCard> {
  late List<OpeningHours> _hours;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // Seven days, starting from what is saved; days that were never set default to 08:30-21:00.
    _hours = [
      for (var day = 0; day < 7; day++)
        widget.profile.hours.firstWhere(
          (h) => h.day == day,
          orElse: () => OpeningHours(
            day: day,
            closed: false,
            opens: '08:30',
            closes: '21:00',
          ),
        ),
    ];
  }

  String _hhmm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  TimeOfDay _parse(String? value) {
    final parts = (value ?? '08:00').split(':');
    return TimeOfDay(
      hour: int.tryParse(parts.first) ?? 8,
      minute: int.tryParse(parts.last) ?? 0,
    );
  }

  void _update(int day, {bool? closed, String? opens, String? closes}) {
    setState(() {
      final old = _hours[day];
      _hours[day] = OpeningHours(
        day: day,
        closed: closed ?? old.closed,
        opens: opens ?? old.opens ?? '08:30',
        closes: closes ?? old.closes ?? '21:00',
      );
    });
  }

  Future<void> _pick(int day, {required bool opening}) async {
    final old = _hours[day];
    final picked = await showTimePicker(
      context: context,
      initialTime: _parse(opening ? old.opens : old.closes),
    );
    if (picked == null) return;
    _update(
      day,
      opens: opening ? _hhmm(picked) : null,
      closes: opening ? null : _hhmm(picked),
    );
  }

  Future<void> _save() async {
    for (final h in _hours) {
      if (!h.closed && (h.opens ?? '').compareTo(h.closes ?? '') >= 0) {
        showMessage(
          context,
          context.tr(
            'وقت الفتح يجب أن يسبق وقت الإغلاق (${dayName(context, h.day)}).',
            'Opening time must be before closing time (${dayName(context, h.day)}).',
          ),
        );
        return;
      }
    }
    setState(() => _saving = true);
    try {
      await PharmacyAdminApi.saveHours(_hours);
      if (!mounted) return;
      showMessage(
        context,
        context.tr('تم حفظ ساعات العمل.', 'Opening hours saved.'),
      );
      await widget.onSaved();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('ساعات العمل', 'Opening hours'),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: ShifaColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (widget.profile.hours.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              context.tr(
                'لم تنشر ساعات العمل بعد. عدّل الأوقات ثم احفظ لنشرها.',
                'You have not published opening hours yet. Adjust the times and save to publish them.',
              ),
              style: const TextStyle(color: ShifaColors.warning),
            ),
          ),
        const SizedBox(height: 8),
        for (final h in _hours)
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(vertical: 3),
            child: LayoutBuilder(
              builder: (context, constraints) => Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: ShifaSpacing.xs,
                runSpacing: ShifaSpacing.xs,
                children: [
                  SizedBox(
                    width: constraints.maxWidth < 420
                        ? constraints.maxWidth
                        : 84,
                    child: Text(dayName(context, h.day)),
                  ),
                  Switch(
                    value: !h.closed,
                    onChanged: (open) => _update(h.day, closed: !open),
                  ),
                  if (h.closed)
                    Text(
                      context.tr('مغلقة', 'Closed'),
                      style: const TextStyle(color: ShifaColors.error),
                    )
                  else ...[
                    OutlinedButton(
                      onPressed: () => _pick(h.day, opening: true),
                      child: Text(
                        h.opens ?? '',
                        textDirection: TextDirection.ltr,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Text('–'),
                    ),
                    OutlinedButton(
                      onPressed: () => _pick(h.day, opening: false),
                      child: Text(
                        h.closes ?? '',
                        textDirection: TextDirection.ltr,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(context.tr('حفظ ساعات العمل', 'Save opening hours')),
          ),
        ),
      ],
    ),
  );
}

class _ZoneRow {
  _ZoneRow(String area, String fee)
    : area = TextEditingController(text: area),
      fee = TextEditingController(text: fee);

  final TextEditingController area;
  final TextEditingController fee;

  void dispose() {
    area.dispose();
    fee.dispose();
  }
}

class _ZonesCard extends StatefulWidget {
  const _ZonesCard({required this.profile, required this.onSaved});

  final PharmacyProfile profile;
  final Future<void> Function() onSaved;

  @override
  State<_ZonesCard> createState() => _ZonesCardState();
}

class _ZonesCardState extends State<_ZonesCard> {
  late final List<_ZoneRow> _rows = [
    for (final z in widget.profile.deliveryZones)
      _ZoneRow(z.area, z.fee.toStringAsFixed(2)),
  ];
  bool _saving = false;

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final zones = <DeliveryZone>[];
    final seen = <String>{};
    for (final row in _rows) {
      final area = row.area.text.trim();
      final fee = double.tryParse(row.fee.text.trim());
      if (area.isEmpty || fee == null || fee < 0 || !seen.add(area)) {
        showMessage(
          context,
          context.tr(
            'لكل منطقة اسم غير مكرر ورسم توصيل صحيح (0 أو أكثر).',
            'Each zone needs a unique name and a valid fee (0 or more).',
          ),
        );
        return;
      }
      zones.add(DeliveryZone(area: area, fee: fee));
    }
    setState(() => _saving = true);
    try {
      await PharmacyAdminApi.saveZones(zones);
      if (!mounted) return;
      showMessage(
        context,
        context.tr('تم حفظ مناطق التوصيل.', 'Delivery zones saved.'),
      );
      await widget.onSaved();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('مناطق التوصيل', 'Delivery zones'),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: ShifaColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          context.tr(
            'المناطق التي توصّل إليها ورسم كل منها. يضاف الرسم إلى مجموع الطلب.',
            'The areas you deliver to and the fee for each. The fee is added to the order total.',
          ),
          style: const TextStyle(color: ShifaColors.textSecondary, height: 1.5),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < _rows.length; i++)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: ShifaSpacing.sm),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final areaField = TextField(
                  controller: _rows[i].area,
                  decoration: InputDecoration(
                    labelText: context.tr('المنطقة', 'Area'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                );
                final feeField = TextField(
                  controller: _rows[i].fee,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: context.tr('الرسوم ₪', 'Fee ₪'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                );
                final removeButton = IconButton(
                  tooltip: context.tr('حذف', 'Delete'),
                  onPressed: () => setState(() => _rows.removeAt(i).dispose()),
                  icon: const Icon(Icons.delete_outline_rounded),
                );
                if (constraints.maxWidth < 440) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      areaField,
                      const SizedBox(height: ShifaSpacing.sm),
                      Row(
                        children: [
                          Expanded(child: feeField),
                          removeButton,
                        ],
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(flex: 3, child: areaField),
                    const SizedBox(width: ShifaSpacing.sm),
                    Expanded(flex: 2, child: feeField),
                    removeButton,
                  ],
                );
              },
            ),
          ),
        Wrap(
          spacing: ShifaSpacing.sm,
          runSpacing: ShifaSpacing.sm,
          children: [
            OutlinedButton.icon(
              onPressed: () => setState(() => _rows.add(_ZoneRow('', '5.00'))),
              icon: const Icon(Icons.add_rounded),
              label: Text(context.tr('إضافة منطقة', 'Add a zone')),
            ),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(context.tr('حفظ المناطق', 'Save zones')),
            ),
          ],
        ),
      ],
    ),
  );
}
