import 'package:flutter/material.dart';

import '../../models/patient_tools.dart';
import '../../theme_tokens.dart';
import '../../widgets/navigation/patient_shell.dart';
import '../../widgets/sample_badge.dart';

class MedicineDonationScreen extends StatefulWidget {
  const MedicineDonationScreen({super.key});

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
  final List<MedicineDonation> _donations = [];
  String? _form;
  DateTime? _expiryDate;
  bool _showDonations = false;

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

  String _dateLabel(DateTime date) =>
      '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';

  Future<void> _selectExpiryDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _expiryDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'اختر تاريخ انتهاء الصلاحية',
      cancelText: 'إلغاء',
      confirmText: 'اختيار',
    );
    if (selected != null) setState(() => _expiryDate = selected);
  }

  void _showAttachmentNotice() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('إرفاق الصور غير مفعّل في هذه المعاينة.')),
    );
  }

  void _submitDonation() {
    if (!_formKey.currentState!.validate() || _expiryDate == null) {
      if (_expiryDate == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('يرجى تحديد تاريخ انتهاء الصلاحية.')),
        );
      }
      return;
    }
    setState(() {
      _donations.insert(
        0,
        MedicineDonation(
          medicineName: _name.text.trim(),
          strength: _strength.text.trim(),
          form: _form!,
          quantity: _quantity.text.trim(),
          expiryDate: _expiryDate!,
          storageConditions: _storage.text.trim(),
          notes: _notes.text.trim(),
          approximateArea: _area.text.trim(),
          status: DonationStatus.pendingReview,
          submittedAt: DateTime.now(),
        ),
      );
      _showDonations = true;
      _formKey.currentState!.reset();
      _name.clear();
      _strength.clear();
      _quantity.clear();
      _storage.clear();
      _notes.clear();
      _area.clear();
      _form = null;
      _expiryDate = null;
    });
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: 'التبرع بالأدوية',
    selectedIndex: 3,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'التبرع بالأدوية',
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'سجّل بيانات الدواء لمعاينة طلب تبرع. لا يحدث تسليم أو تبادل عبر التطبيق.',
          style: TextStyle(color: shifaMuted, height: 1.6),
        ),
        const SizedBox(height: 15),
        const SampleBadge(),
        const SizedBox(height: 14),
        _SafetyNotice(),
        const SizedBox(height: 18),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
              value: false,
              label: Text('إضافة تبرع'),
              icon: Icon(Icons.add_circle_outline),
            ),
            ButtonSegment(
              value: true,
              label: Text('تبرعاتي'),
              icon: Icon(Icons.list_alt_rounded),
            ),
          ],
          selected: {_showDonations},
          onSelectionChanged: (selection) =>
              setState(() => _showDonations = selection.first),
        ),
        const SizedBox(height: 18),
        if (_showDonations)
          _MyDonations(donations: _donations, dateLabel: _dateLabel)
        else
          _buildForm(context),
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
          label: 'اسم الدواء',
          hint: 'اكتب الاسم كما يظهر على العبوة',
          validator: _required,
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 540;
            final strength = _DonationField(
              controller: _strength,
              label: 'التركيز',
              hint: 'كما هو مدوّن على العبوة',
              validator: _required,
            );
            final quantity = _DonationField(
              controller: _quantity,
              label: 'الكمية',
              hint: 'مثال: عدد العبوات',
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
          decoration: const InputDecoration(
            labelText: 'الشكل الدوائي',
            border: OutlineInputBorder(),
            filled: true,
            fillColor: Colors.white,
          ),
          items:
              const [
                    'أقراص',
                    'كبسولات',
                    'شراب',
                    'كريم أو مرهم',
                    'قطرات',
                    'شكل آخر',
                  ]
                  .map(
                    (value) =>
                        DropdownMenuItem(value: value, child: Text(value)),
                  )
                  .toList(),
          onChanged: (value) => setState(() => _form = value),
          validator: (value) => value == null ? 'اختر الشكل الدوائي' : null,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _selectExpiryDate,
          icon: const Icon(Icons.event_outlined),
          label: Text(
            _expiryDate == null
                ? 'تاريخ انتهاء الصلاحية'
                : 'انتهاء الصلاحية: ${_dateLabel(_expiryDate!)}',
          ),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 540;
            return compact
                ? Column(
                    children: [
                      _AttachmentCard(
                        title: 'صورة العبوة',
                        icon: Icons.medication_outlined,
                        onTap: _showAttachmentNotice,
                      ),
                      const SizedBox(height: 10),
                      _AttachmentCard(
                        title: 'صورة تاريخ الصلاحية',
                        icon: Icons.photo_camera_back_outlined,
                        onTap: _showAttachmentNotice,
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        child: _AttachmentCard(
                          title: 'صورة العبوة',
                          icon: Icons.medication_outlined,
                          onTap: _showAttachmentNotice,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _AttachmentCard(
                          title: 'صورة تاريخ الصلاحية',
                          icon: Icons.photo_camera_back_outlined,
                          onTap: _showAttachmentNotice,
                        ),
                      ),
                    ],
                  );
          },
        ),
        const SizedBox(height: 12),
        _DonationField(
          controller: _storage,
          label: 'ظروف التخزين',
          hint: 'اذكر ما تعرفه عن طريقة التخزين',
          validator: _required,
          maxLines: 2,
        ),
        const SizedBox(height: 12),
        _DonationField(
          controller: _area,
          label: 'المنطقة التقريبية للتبرع',
          hint: 'المدينة أو المنطقة فقط، دون عنوان أو بيانات شخصية',
          validator: _required,
          prefixIcon: const Icon(Icons.location_on_outlined),
        ),
        const SizedBox(height: 12),
        _DonationField(
          controller: _notes,
          label: 'معلومات إضافية (اختياري)',
          hint: 'ملاحظات عن حالة العبوة أو معلومات أخرى',
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _submitDonation,
          icon: const Icon(Icons.volunteer_activism_outlined),
          label: const Text('حفظ كطلب تجريبي'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
        ),
        const SizedBox(height: 9),
        const Text(
          'سيُحفظ الطلب مؤقتًا في هذه الجلسة فقط، بحالة «بانتظار المراجعة».',
          textAlign: TextAlign.center,
          style: TextStyle(color: shifaMuted, fontSize: 12, height: 1.5),
        ),
      ],
    ),
  );

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'هذا الحقل مطلوب' : null;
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
      fillColor: Colors.white,
    ),
  );
}

class _AttachmentCard extends StatelessWidget {
  const _AttachmentCard({
    required this.title,
    required this.icon,
    required this.onTap,
  });
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onTap,
    style: OutlinedButton.styleFrom(
      padding: const EdgeInsets.all(17),
      alignment: Alignment.centerRight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    child: Row(
      children: [
        Icon(icon, color: shifaGreen),
        const SizedBox(width: 10),
        Expanded(child: Text(title)),
        const Icon(Icons.attach_file_rounded, size: 18),
      ],
    ),
  );
}

class _SafetyNotice extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF5E8),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFF1E2C6)),
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.health_and_safety_outlined, color: Color(0xFF9B6A22)),
            SizedBox(width: 9),
            Expanded(
              child: Text(
                'التبرع لا يعني قبول الدواء',
                style: TextStyle(
                  color: Color(0xFF74551F),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
        Text(
          'يتطلب أي قبول مراجعة مختص والتحقق من الصلاحية وسلامة العبوة وظروف التخزين والالتزام بالقوانين المحلية. صورة العبوة وحدها لا تثبت صلاحية الدواء. لا تتبادل الأدوية مباشرة مع مستخدمين آخرين.',
          style: TextStyle(
            color: Color(0xFF78643D),
            height: 1.55,
            fontSize: 12,
          ),
        ),
      ],
    ),
  );
}

class _MyDonations extends StatelessWidget {
  const _MyDonations({required this.donations, required this.dateLabel});
  final List<MedicineDonation> donations;
  final String Function(DateTime) dateLabel;

  @override
  Widget build(BuildContext context) {
    const statusColors = {
      DonationStatus.pendingReview: Color(0xFF9B6A22),
      DonationStatus.underReview: Color(0xFF5576A8),
      DonationStatus.preliminarilyAccepted: shifaDeepGreen,
      DonationStatus.rejected: Color(0xFFAA5148),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'حالات الطلب',
          style: TextStyle(
            color: shifaInk,
            fontWeight: FontWeight.w800,
            fontSize: 17,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final status in DonationStatus.values)
              Chip(
                label: Text(
                  status.arabicLabel,
                  style: TextStyle(color: statusColors[status], fontSize: 11),
                ),
                backgroundColor: statusColors[status]!.withValues(alpha: .1),
                side: BorderSide.none,
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (donations.isEmpty)
          const Card(
            color: Colors.white,
            child: Padding(
              padding: EdgeInsets.all(22),
              child: Text(
                'لم تضف طلبات تجريبية بعد. استخدم «إضافة تبرع» لعرض الطلب في هذه القائمة.',
                textAlign: TextAlign.center,
                style: TextStyle(color: shifaMuted, height: 1.55),
              ),
            ),
          )
        else
          for (final donation in donations)
            Card(
              color: Colors.white,
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(17),
                side: const BorderSide(color: Color(0xFFE9F0EC)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            donation.medicineName,
                            style: const TextStyle(
                              color: shifaInk,
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                        ),
                        Chip(
                          label: Text(
                            donation.status.arabicLabel,
                            style: TextStyle(
                              color: statusColors[donation.status],
                              fontSize: 11,
                            ),
                          ),
                          backgroundColor: statusColors[donation.status]!
                              .withValues(alpha: .1),
                          side: BorderSide.none,
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${donation.strength} · ${donation.form} · الكمية: ${donation.quantity}',
                      style: const TextStyle(color: shifaMuted, height: 1.5),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'انتهاء الصلاحية: ${dateLabel(donation.expiryDate)} · المنطقة التقريبية: ${donation.approximateArea}',
                      style: const TextStyle(
                        color: shifaMuted,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        const SizedBox(height: 5),
        const Text(
          'الحالات للعرض فقط. لا يحدث اعتماد أو تسليم فعلي، ولا تُحفظ الطلبات بعد إغلاق الصفحة.',
          style: TextStyle(color: shifaMuted, fontSize: 12, height: 1.5),
        ),
      ],
    );
  }
}
