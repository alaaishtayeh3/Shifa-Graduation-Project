import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/user_address.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';

class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key});

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  List<UserAddress> _addresses = const [];
  bool _loading = true;
  bool _working = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final addresses = await AddressesApi.list();
      if (!mounted) return;
      setState(() {
        _addresses = addresses;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _edit({UserAddress? address}) async {
    final fields = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (_) => _AddressFormDialog(address: address),
    );
    if (fields == null || !mounted) return;
    setState(() => _working = true);
    try {
      if (address == null) {
        await AddressesApi.create(fields);
      } else {
        await AddressesApi.update(address.id, fields);
      }
      await _load();
      if (!mounted) return;
      _message(
        address == null
            ? context.tr('تمت إضافة العنوان بنجاح.', 'Address added.')
            : context.tr('تم تحديث العنوان بنجاح.', 'Address updated.'),
      );
    } catch (error) {
      if (mounted) _message(error.toString());
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _delete(UserAddress address) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('حذف العنوان', 'Delete address')),
        content: Text(
          context.tr(
            'هل تريد حذف هذا العنوان؟',
            'Are you sure you want to delete this address?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.tr('إلغاء', 'Cancel')),
          ),
          FilledButton(
            key: const ValueKey('confirm-delete-address'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(context.tr('حذف', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _working = true);
    try {
      await AddressesApi.delete(address.id);
      await _load();
      if (mounted) {
        _message(context.tr('تم حذف العنوان بنجاح.', 'Address deleted.'));
      }
    } catch (error) {
      if (mounted) _message(error.toString());
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF8FBF9),
    appBar: AppBar(
      title: Text(context.tr('عناوين التوصيل', 'Delivery addresses')),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
    ),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: shifaGreen),
                )
              : _error != null
              ? _AddressLoadError(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Text(
                        context.tr(
                          'احفظ عناوينك واستخدمها عند تقديم طلباتك.',
                          'Save and manage the addresses you use for delivery.',
                        ),
                        style: const TextStyle(color: shifaMuted, height: 1.5),
                      ),
                      const SizedBox(height: 16),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FilledButton.icon(
                          key: const ValueKey('add-address'),
                          onPressed: _working ? null : () => _edit(),
                          icon: const Icon(Icons.add_location_alt_outlined),
                          label: Text(context.tr('إضافة عنوان', 'Add address')),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_addresses.isEmpty)
                        _EmptyAddresses(onAdd: _working ? null : () => _edit())
                      else
                        for (final address in _addresses)
                          _AddressCard(
                            address: address,
                            working: _working,
                            onEdit: () => _edit(address: address),
                            onDelete: () => _delete(address),
                          ),
                    ],
                  ),
                ),
        ),
      ),
    ),
  );
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({
    required this.address,
    required this.working,
    required this.onEdit,
    required this.onDelete,
  });

  final UserAddress address;
  final bool working;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final label = switch (address.label) {
      'home' => context.tr('المنزل', 'Home'),
      'work' => context.tr('العمل', 'Work'),
      _ => context.tr('أخرى', 'Other'),
    };
    final addressLine = [
      address.street,
      address.neighborhood,
      address.area,
      address.city,
    ].join('، ');
    final optional = [
      address.buildingDetails,
      address.deliveryInstructions,
    ].whereType<String>().where((value) => value.trim().isNotEmpty);

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: const BorderSide(color: Color(0xFFE6EFEA)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  address.label == 'home'
                      ? Icons.home_outlined
                      : address.label == 'work'
                      ? Icons.work_outline
                      : Icons.location_on_outlined,
                  color: shifaGreen,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: shifaInk,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (address.isDefault)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(context.tr('الافتراضي', 'Default')),
                    avatar: const Icon(Icons.check_circle_outline, size: 16),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              addressLine,
              style: const TextStyle(color: shifaInk, height: 1.5),
            ),
            for (final line in optional)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  line,
                  style: const TextStyle(color: shifaMuted, height: 1.4),
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              children: [
                TextButton.icon(
                  key: ValueKey('edit-address-${address.id}'),
                  onPressed: working ? null : onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(context.tr('تعديل', 'Edit')),
                ),
                TextButton.icon(
                  key: ValueKey('delete-address-${address.id}'),
                  onPressed: working ? null : onDelete,
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.redAccent,
                  ),
                  label: Text(
                    context.tr('حذف', 'Delete'),
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyAddresses extends StatelessWidget {
  const _EmptyAddresses({required this.onAdd});
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 52, horizontal: 20),
    child: Column(
      children: [
        const Icon(Icons.location_on_outlined, size: 46, color: shifaGreen),
        const SizedBox(height: 12),
        Text(
          context.tr('لا توجد عناوين محفوظة بعد.', 'No saved addresses yet.'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          context.tr('أضف عنوانك للبدء.', 'Add an address to get started.'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: shifaMuted),
        ),
        const SizedBox(height: 10),
        TextButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add),
          label: Text(context.tr('إضافة عنوان', 'Add address')),
        ),
      ],
    ),
  );
}

class _AddressLoadError extends StatelessWidget {
  const _AddressLoadError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: Text(context.tr('إعادة المحاولة', 'Retry')),
          ),
        ],
      ),
    ),
  );
}

class _AddressFormDialog extends StatefulWidget {
  const _AddressFormDialog({this.address});
  final UserAddress? address;

  @override
  State<_AddressFormDialog> createState() => _AddressFormDialogState();
}

class _AddressFormDialogState extends State<_AddressFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _city = TextEditingController(text: widget.address?.city ?? '');
  late final _area = TextEditingController(text: widget.address?.area ?? '');
  late final _neighborhood = TextEditingController(
    text: widget.address?.neighborhood ?? '',
  );
  late final _street = TextEditingController(
    text: widget.address?.street ?? '',
  );
  late final _building = TextEditingController(
    text: widget.address?.buildingDetails ?? '',
  );
  late final _instructions = TextEditingController(
    text: widget.address?.deliveryInstructions ?? '',
  );
  late String _label = widget.address?.label ?? 'home';
  late bool _isDefault = widget.address?.isDefault ?? false;

  @override
  void dispose() {
    _city.dispose();
    _area.dispose();
    _neighborhood.dispose();
    _street.dispose();
    _building.dispose();
    _instructions.dispose();
    super.dispose();
  }

  String? _required(String? value) => value == null || value.trim().isEmpty
      ? context.tr('هذا الحقل مطلوب.', 'This field is required.')
      : null;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      context.tr(
        widget.address == null ? 'إضافة عنوان' : 'تعديل العنوان',
        widget.address == null ? 'Add address' : 'Edit address',
      ),
    ),
    content: SizedBox(
      width: 480,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _label,
                decoration: InputDecoration(
                  labelText: context.tr('اسم العنوان', 'Address label'),
                ),
                items: [
                  DropdownMenuItem(
                    value: 'home',
                    child: Text(context.tr('المنزل', 'Home')),
                  ),
                  DropdownMenuItem(
                    value: 'work',
                    child: Text(context.tr('العمل', 'Work')),
                  ),
                  DropdownMenuItem(
                    value: 'other',
                    child: Text(context.tr('أخرى', 'Other')),
                  ),
                ],
                onChanged: (value) => setState(() => _label = value ?? 'home'),
              ),
              _field(
                _city,
                'المدينة',
                'City',
                keyName: 'address-city',
                maxLength: 120,
              ),
              _field(
                _area,
                'المنطقة',
                'Area',
                keyName: 'address-area',
                maxLength: 120,
              ),
              _field(
                _neighborhood,
                'الحي',
                'Neighborhood',
                keyName: 'address-neighborhood',
                maxLength: 120,
              ),
              _field(
                _street,
                'الشارع',
                'Street',
                keyName: 'address-street',
                maxLength: 180,
              ),
              _field(
                _building,
                'تفاصيل المبنى',
                'Building details',
                required: false,
                keyName: 'address-building',
                maxLength: 500,
              ),
              _field(
                _instructions,
                'تعليمات التوصيل',
                'Delivery instructions',
                required: false,
                keyName: 'address-instructions',
                maxLength: 500,
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _isDefault,
                onChanged: (value) => setState(() => _isDefault = value),
                title: Text(
                  context.tr(
                    'اجعله عنوانك الافتراضي',
                    'Make this my default address',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.tr('إلغاء', 'Cancel')),
      ),
      FilledButton(
        key: const ValueKey('save-address'),
        onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          Navigator.pop(context, <String, Object?>{
            'label': _label,
            'city': _city.text.trim(),
            'area': _area.text.trim(),
            'neighborhood': _neighborhood.text.trim(),
            'street': _street.text.trim(),
            'buildingDetails': _building.text.trim().isEmpty
                ? null
                : _building.text.trim(),
            'deliveryInstructions': _instructions.text.trim().isEmpty
                ? null
                : _instructions.text.trim(),
            'isDefault': _isDefault,
          });
        },
        child: Text(context.tr('حفظ', 'Save')),
      ),
    ],
  );

  Widget _field(
    TextEditingController controller,
    String arabic,
    String english, {
    required String keyName,
    required int maxLength,
    bool required = true,
  }) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: TextFormField(
      key: ValueKey(keyName),
      controller: controller,
      maxLength: maxLength,
      decoration: InputDecoration(
        labelText: context.tr(arabic, english),
        counterText: '',
      ),
      validator: required ? _required : null,
    ),
  );
}
