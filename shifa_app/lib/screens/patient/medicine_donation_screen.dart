import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/donation_record.dart';
import '../../models/home_medicine.dart';
import '../../models/json_helpers.dart';
import '../../services/file_choice.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// The medicine forms a donor can choose: the Arabic text is what is saved, the English text
/// is only for display.
const _forms = <(String, String)>[
  ('أقراص', 'Tablets'),
  ('كبسولات', 'Capsules'),
  ('شراب', 'Syrup'),
  ('كريم أو مرهم', 'Cream or ointment'),
  ('قطرات', 'Drops'),
  ('شكل آخر', 'Other'),
];

class MedicineDonationScreen extends StatefulWidget {
  const MedicineDonationScreen({super.key, this.prefill});

  /// A medicine from the home box whose details fill the form.
  final HomeMedicine? prefill;

  @override
  State<MedicineDonationScreen> createState() => _MedicineDonationScreenState();
}

class _MedicineDonationScreenState extends State<MedicineDonationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _strength = TextEditingController();
  final _quantity = TextEditingController();
  final _storage = TextEditingController();
  final _notes = TextEditingController();
  final _area = TextEditingController();
  String? _form;
  DateTime? _expiryDate;
  ChosenFile? _photo;
  bool _showDonations = false;
  bool _submitting = false;
  int _version = 0;

  @override
  void initState() {
    super.initState();
    final item = widget.prefill;
    if (item != null) {
      _name.text = item.name;
      _strength.text = item.strength ?? '';
      _quantity.text = item.quantity ?? '';
      _expiryDate = DateTime.tryParse(item.expiryDate);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _strength.dispose();
    _quantity.dispose();
    _storage.dispose();
    _notes.dispose();
    _area.dispose();
    super.dispose();
  }

  Future<void> _selectExpiryDate() async {
    final today = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _expiryDate ?? today,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: DateTime(2100),
      helpText: context.tr(
        'اختر تاريخ انتهاء الصلاحية',
        'Choose the expiry date',
      ),
    );
    if (selected != null) setState(() => _expiryDate = selected);
  }

  Future<void> _pickPhoto() async {
    try {
      final file = await FileChoice.pick(allowPdf: false);
      if (file != null && mounted) setState(() => _photo = file);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final valid = _formKey.currentState!.validate();
    if (_expiryDate == null) {
      showMessage(
        context,
        context.tr(
          'يرجى تحديد تاريخ انتهاء الصلاحية.',
          'Please choose the expiry date.',
        ),
      );
      return;
    }
    if (!valid) return;
    setState(() => _submitting = true);
    try {
      await DonationsApi.create(
        medicineName: _name.text.trim(),
        strength: _strength.text.trim(),
        form: _form!,
        quantity: _quantity.text.trim(),
        expiryDate: apiDate(_expiryDate!),
        approximateArea: _area.text.trim(),
        storageConditions: _storage.text.trim(),
        notes: _notes.text.trim(),
        photoBytes: _photo?.bytes,
        photoName: _photo?.name,
      );
      if (!mounted) return;
      showMessage(
        context,
        context.tr(
          'تم إرسال طلب التبرع وهو بانتظار المراجعة.',
          'Your donation request was sent and is waiting for review.',
        ),
      );
      setState(() {
        _showDonations = true;
        _version++;
        _formKey.currentState!.reset();
        for (final c in [
          _name,
          _strength,
          _quantity,
          _storage,
          _notes,
          _area,
        ]) {
          c.clear();
        }
        _form = null;
        _expiryDate = null;
        _photo = null;
      });
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('التبرع بالأدوية', 'Donate medicines'),
    selectedIndex: 3,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('التبرع بالأدوية', 'Donate medicines'),
          subtitle: context.tr(
            'سجّل بيانات الدواء ليراجع الصيدلي طلب التبرع. لا يحدث تسليم أو تبادل عبر التطبيق.',
            'Enter the medicine details for a pharmacist to review your donation request. Nothing is handed over or exchanged through the app.',
          ),
        ),
        const _SafetyNotice(),
        const SizedBox(height: 18),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(
              value: false,
              label: Text(context.tr('إضافة تبرع', 'New donation')),
              icon: const Icon(Icons.add_circle_outline),
            ),
            ButtonSegment(
              value: true,
              label: Text(context.tr('تبرعاتي', 'My donations')),
              icon: const Icon(Icons.list_alt_rounded),
            ),
          ],
          selected: {_showDonations},
          onSelectionChanged: (selection) =>
              setState(() => _showDonations = selection.first),
        ),
        const SizedBox(height: 18),
        AuthGate(
          builder: (context) => _showDonations
              ? _MyDonations(key: ValueKey('donations$_version'))
              : _buildForm(context),
        ),
      ],
    ),
  );

  Widget _buildForm(BuildContext context) => Form(
    key: _formKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DonationField(
          controller: _name,
          label: context.tr('اسم الدواء', 'Medicine name'),
          hint: context.tr(
            'اكتب الاسم كما يظهر على العبوة',
            'Write the name as it appears on the package',
          ),
          validator: _required,
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 540;
            final strength = _DonationField(
              controller: _strength,
              label: context.tr('التركيز', 'Strength'),
              hint: context.tr(
                'كما هو مدوّن على العبوة',
                'As written on the package',
              ),
              validator: _required,
            );
            final quantity = _DonationField(
              controller: _quantity,
              label: context.tr('الكمية', 'Quantity'),
              hint: context.tr('مثال: عدد العبوات', 'e.g. number of packs'),
              validator: _required,
            );
            return compact
                ? Column(
                    children: [strength, const SizedBox(height: 12), quantity],
                  )
                : Row(
                    children: [
                      Expanded(child: strength),
                      const SizedBox(width: 12),
                      Expanded(child: quantity),
                    ],
                  );
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _form,
          decoration: InputDecoration(
            labelText: context.tr('الشكل الدوائي', 'Form'),
            border: const OutlineInputBorder(),
            filled: true,
            fillColor: ShifaColors.surface,
          ),
          items: [
            for (final (ar, en) in _forms)
              DropdownMenuItem(value: ar, child: Text(context.tr(ar, en))),
          ],
          onChanged: (value) => setState(() => _form = value),
          validator: (value) => value == null
              ? context.tr('اختر الشكل الدوائي', 'Choose the form')
              : null,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _selectExpiryDate,
          icon: const Icon(Icons.event_outlined),
          label: Text(
            _expiryDate == null
                ? context.tr('تاريخ انتهاء الصلاحية', 'Expiry date')
                : context.tr(
                    'انتهاء الصلاحية: ${ltr(formatDate(_expiryDate))}',
                    'Expires: ${ltr(formatDate(_expiryDate))}',
                  ),
          ),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
        ),
        const SizedBox(height: 12),
        _AttachmentCard(
          title: _photo == null
              ? context.tr('صورة العبوة (اختياري)', 'Package photo (optional)')
              : _photo!.name,
          icon: _photo == null
              ? Icons.medication_outlined
              : Icons.check_circle_outline,
          onTap: _pickPhoto,
          onClear: _photo == null ? null : () => setState(() => _photo = null),
        ),
        const SizedBox(height: 12),
        _DonationField(
          controller: _storage,
          label: context.tr('ظروف التخزين', 'Storage conditions'),
          hint: context.tr(
            'اذكر ما تعرفه عن طريقة التخزين',
            'Say what you know about how it was stored',
          ),
          validator: _required,
          maxLines: 2,
        ),
        const SizedBox(height: 12),
        _DonationField(
          controller: _area,
          label: context.tr('المنطقة التقريبية للتبرع', 'Approximate area'),
          hint: context.tr(
            'المدينة أو المنطقة فقط، دون عنوان أو بيانات شخصية',
            'City or area only, no address or personal details',
          ),
          validator: _required,
          prefixIcon: const Icon(Icons.location_on_outlined),
        ),
        const SizedBox(height: 12),
        _DonationField(
          controller: _notes,
          label: context.tr(
            'معلومات إضافية (اختياري)',
            'Extra information (optional)',
          ),
          hint: context.tr(
            'ملاحظات عن حالة العبوة أو معلومات أخرى',
            'Notes about the condition of the package',
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _submitting ? null : _submit,
          icon: _submitting
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.volunteer_activism_outlined),
          label: Text(
            _submitting
                ? context.tr('جارٍ الإرسال...', 'Sending...')
                : context.tr('إرسال طلب التبرع', 'Send donation request'),
          ),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
        ),
        const SizedBox(height: 9),
        Text(
          context.tr(
            'سيراجع الصيدلي الطلب، وتظهر حالته في «تبرعاتي». عند القبول المبدئي تحصل على نقاط مكافآت.',
            'A pharmacist will review the request and its status appears under "My donations". A preliminary acceptance earns reward points.',
          ),
          textAlign: TextAlign.center,
          style: TextStyle(color: shifaMuted, fontSize: 12, height: 1.5),
        ),
      ],
    ),
  );

  String? _required(String? value) => value == null || value.trim().isEmpty
      ? context.tr('هذا الحقل مطلوب', 'This field is required')
      : null;
}

class _DonationField extends StatelessWidget {
  const _DonationField({
    required this.controller,
    required this.label,
    this.hint,
    this.validator,
    this.maxLines = 1,
    this.prefixIcon,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? Function(String?)? validator;
  final int maxLines;
  final Widget? prefixIcon;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    validator: validator,
    maxLines: maxLines,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefixIcon,
      border: const OutlineInputBorder(),
      filled: true,
      fillColor: ShifaColors.surface,
    ),
  );
}

class _AttachmentCard extends StatelessWidget {
  const _AttachmentCard({
    required this.title,
    required this.icon,
    required this.onTap,
    this.onClear,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ShifaColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ShifaColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: shifaGreen),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(color: shifaInk, fontWeight: FontWeight.w600),
            ),
          ),
          if (onClear != null)
            IconButton(
              tooltip: context.tr('إزالة الصورة', 'Remove the photo'),
              onPressed: onClear,
              icon: const Icon(Icons.close_rounded),
              visualDensity: VisualDensity.compact,
            )
          else
            Icon(Icons.upload_file_rounded, color: shifaMuted),
        ],
      ),
    ),
  );
}

class _SafetyNotice extends StatelessWidget {
  const _SafetyNotice();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: ShifaColors.warningContainer,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: ShifaColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.health_and_safety_outlined, color: ShifaColors.warning),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                context.tr(
                  'التبرع لا يعني قبول الدواء',
                  'A donation request does not mean the medicine is accepted',
                ),
                style: TextStyle(
                  color: ShifaColors.warning,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          context.tr(
            'يتطلب أي قبول مراجعة مختص والتحقق من الصلاحية وسلامة العبوة وظروف التخزين والالتزام بالقوانين المحلية. صورة العبوة وحدها لا تثبت صلاحية الدواء. لا تتبادل الأدوية مباشرة مع مستخدمين آخرين.',
            'Any acceptance needs a specialist to check the expiry, the package and the storage conditions, and to follow local laws. A photo of the package alone does not prove the medicine is safe. Do not exchange medicines directly with other users.',
          ),
          style: TextStyle(
            color: ShifaColors.warning,
            height: 1.55,
            fontSize: 12,
          ),
        ),
      ],
    ),
  );
}

class _MyDonations extends StatelessWidget {
  const _MyDonations({super.key});

  Future<void> _withdraw(
    BuildContext context,
    DonationRecord donation,
    Future<void> Function() reload,
  ) async {
    final ok = await confirmAction(
      context,
      title: context.tr('سحب التبرع', 'Withdraw the donation'),
      message: context.tr(
        'سحب طلب تبرع ${donation.medicineName}؟',
        'Withdraw the donation request for ${donation.medicineName}?',
      ),
      confirmLabel: context.tr('سحب', 'Withdraw'),
    );
    if (!ok || !context.mounted) return;
    try {
      await DonationsApi.withdraw(donation.id);
      if (context.mounted) await reload();
    } catch (error) {
      if (context.mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => AsyncSection<List<DonationRecord>>(
    load: DonationsApi.list,
    builder: (context, donations, reload) {
      if (donations.isEmpty) {
        return SectionCard(
          padding: const EdgeInsets.all(24),
          child: Text(
            context.tr(
              'لم ترسل أي طلب تبرع بعد. استخدم «إضافة تبرع».',
              'You have not sent any donation request yet. Use "New donation".',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: shifaMuted, height: 1.5),
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final donation in donations)
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          donation.medicineName,
                          style: TextStyle(
                            color: shifaInk,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      StatusChip(
                        label: donationStatusLabel(context, donation.status),
                        color: donationStatusColor(donation.status),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${donation.strength} · ${donation.form} · ${context.tr('الكمية', 'Quantity')}: ${donation.quantity}',
                    style: TextStyle(color: shifaMuted, height: 1.5),
                  ),
                  Text(
                    context.tr(
                      'انتهاء الصلاحية: ${ltr(donation.expiryDate)} · المنطقة التقريبية: ${donation.approximateArea}',
                      'Expires: ${ltr(donation.expiryDate)} · Area: ${donation.approximateArea}',
                    ),
                    style: TextStyle(
                      color: shifaMuted,
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                  if (donation.reviewNote != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        context.tr('ملاحظة المراجع: ', "Reviewer's note: ") +
                            donation.reviewNote!,
                        style: TextStyle(
                          color: donationStatusColor(donation.status),
                          height: 1.5,
                        ),
                      ),
                    ),
                  if (donation.canWithdraw)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () => _withdraw(context, donation, reload),
                        icon: const Icon(Icons.undo_rounded, size: 18),
                        label: Text(context.tr('سحب الطلب', 'Withdraw')),
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );
}
