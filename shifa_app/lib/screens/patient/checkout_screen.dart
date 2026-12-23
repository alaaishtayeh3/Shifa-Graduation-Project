import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/cart_item.dart';
import '../../models/json_helpers.dart';
import '../../models/pharmacy_profile.dart';
import '../../services/cart_store.dart';
import '../../services/patient_api.dart';
import '../../services/pending_prescription.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// Places an order with one pharmacy from the cart lines of that pharmacy.
class CheckoutScreen extends StatelessWidget {
  const CheckoutScreen({super.key, required this.items, this.cart});

  final List<CartItem> items;

  /// Where to remove the lines after the order is placed (tests pass their own).
  final CartStore? cart;

  @override
  Widget build(BuildContext context) {
    final pharmacyId = items.isEmpty ? null : items.first.pharmacyId;
    return PatientShell(
      title: context.tr('إتمام الطلب', 'Checkout'),
      selectedIndex: 7,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeading(
            title: context.tr('إتمام الطلب', 'Checkout'),
            subtitle: items.isEmpty
                ? null
                : context.tr(
                    'الطلب من ${items.first.pharmacyName} (${items.first.pharmacyArea})',
                    'Ordering from ${items.first.pharmacyName} (${items.first.pharmacyArea})',
                  ),
          ),
          if (items.isEmpty)
            _Message(
              context.tr(
                'لا توجد أدوية في هذا الطلب.',
                'There are no medicines in this order.',
              ),
            )
          else if (pharmacyId == null ||
              items.any((i) => i.pharmacyId != pharmacyId))
            _Message(
              context.tr(
                'تعذّر تحديد الصيدلية لهذه الأدوية. احذفها من السلة وأضفها من جديد من صفحة المقارنة.',
                'We could not tell which pharmacy these medicines are from. Remove them from the cart and add them again from the comparison page.',
              ),
            )
          else
            AuthGate(
              roles: const {'patient'},
              builder: (context) => AsyncSection<PharmacyProfile>(
                load: () => PharmaciesApi.profile(pharmacyId),
                builder: (context, pharmacy, _) => _CheckoutForm(
                  items: items,
                  pharmacy: pharmacy,
                  cart: cart ?? CartStore.instance,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: ShifaColors.textSecondary, height: 1.6),
    ),
  );
}

class _CheckoutForm extends StatefulWidget {
  const _CheckoutForm({
    required this.items,
    required this.pharmacy,
    required this.cart,
  });

  final List<CartItem> items;
  final PharmacyProfile pharmacy;
  final CartStore cart;

  @override
  State<_CheckoutForm> createState() => _CheckoutFormState();
}

class _CheckoutFormState extends State<_CheckoutForm> {
  final _formKey = GlobalKey<FormState>();
  final _address = TextEditingController();
  final _notes = TextEditingController();
  String _fulfillment = 'pickup';
  String? _area;
  bool _submitting = false;

  bool get _canDeliver =>
      widget.pharmacy.deliveryAvailable &&
      widget.pharmacy.deliveryZones.isNotEmpty;

  double get _itemsTotal =>
      widget.items.fold(0, (sum, item) => sum + item.lineTotal);

  double get _fee {
    if (_fulfillment != 'delivery') return 0;
    final zone = widget.pharmacy.deliveryZones.where((z) => z.area == _area);
    return zone.isEmpty ? 0 : zone.first.fee;
  }

  @override
  void dispose() {
    _address.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true || _submitting) return;
    setState(() => _submitting = true);
    try {
      final order = await OrdersApi.create(
        pharmacyId: widget.pharmacy.id,
        fulfillment: _fulfillment,
        deliveryAddress: _fulfillment == 'delivery'
            ? _address.text.trim()
            : null,
        deliveryArea: _fulfillment == 'delivery' ? _area : null,
        notes: _notes.text.trim(),
        items: [
          for (final item in widget.items)
            (medicineId: int.parse(item.medicine.id), quantity: item.quantity),
        ],
      );
      // A prescription read on the "Read a prescription" page goes with the order it fed.
      var attached = false;
      final pending = PendingPrescription.instance;
      final file = pending.file;
      if (order.needsPrescription &&
          file != null &&
          pending.coversAny(widget.items.map((i) => i.medicine.id))) {
        try {
          await OrdersApi.uploadPrescription(
            order.id,
            bytes: file.bytes,
            filename: file.name,
          );
          attached = true;
        } catch (_) {
          // The order exists; the patient can upload the prescription on the order page.
        }
      }
      widget.cart.removePharmacy(
        pharmacyId: widget.pharmacy.id,
        pharmacyName: widget.items.first.pharmacyName,
        pharmacyArea: widget.items.first.pharmacyArea,
      );
      if (!mounted) return;
      showMessage(
        context,
        attached
            ? context.tr(
                'تم إنشاء الطلب وإرفاق الوصفة التي قرأتها. ستراجعها الصيدلية قبل التجهيز.',
                'Order created with the prescription you had read attached. The pharmacy will review it first.',
              )
            : order.needsPrescription
            ? context.tr(
                'تم إنشاء الطلب. ارفع الوصفة الطبية لتبدأ الصيدلية بتجهيزه.',
                'Order created. Upload your prescription so the pharmacy can start.',
              )
            : context.tr(
                'تم إرسال الطلب إلى الصيدلية.',
                'Your order was sent to the pharmacy.',
              ),
      );
      Navigator.of(
        context,
      ).pushReplacementNamed(AppRoutes.patientOrderDetail, arguments: order.id);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final needsPrescription = widget.items.any(
      (i) => i.medicine.requiresPrescription,
    );
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            color: ShifaColors.primaryContainer,
            borderColor: ShifaColors.border,
            child: Row(
              children: [
                Icon(
                  Icons.local_pharmacy_outlined,
                  color: ShifaColors.primaryDark,
                  size: 24,
                ),
                const SizedBox(width: ShifaSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.pharmacy.name,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: ShifaColors.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: ShifaSpacing.xxs),
                      Text(
                        '${widget.pharmacy.area} · ${context.tr('طلب منفصل لهذه الصيدلية', 'Separate order with this pharmacy')}',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: ShifaColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'طريقة الاستلام',
                    'How do you want to receive it?',
                  ),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: ShifaColors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: ShifaSpacing.sm),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'pickup',
                      icon: const Icon(Icons.storefront_outlined),
                      label: Text(context.tr('استلام من الصيدلية', 'Pickup')),
                    ),
                    ButtonSegment(
                      value: 'delivery',
                      icon: const Icon(Icons.delivery_dining_outlined),
                      label: Text(context.tr('توصيل', 'Delivery')),
                      enabled: _canDeliver,
                    ),
                  ],
                  selected: {_fulfillment},
                  showSelectedIcon: false,
                  style: ButtonStyle(
                    minimumSize: WidgetStatePropertyAll(
                      const Size.fromHeight(ShifaSizes.touchTarget),
                    ),
                  ),
                  onSelectionChanged: (value) =>
                      setState(() => _fulfillment = value.first),
                ),
                if (!_canDeliver)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      top: ShifaSpacing.xs,
                    ),
                    child: Text(
                      context.tr(
                        'هذه الصيدلية لا تقدّم خدمة التوصيل حاليًا.',
                        'This pharmacy does not offer delivery right now.',
                      ),
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: ShifaColors.textSecondary),
                    ),
                  ),
                if (_fulfillment == 'delivery') ...[
                  const SizedBox(height: ShifaSpacing.md),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _area,
                    decoration: InputDecoration(
                      labelText: context.tr('منطقة التوصيل', 'Delivery area'),
                      border: const OutlineInputBorder(),
                    ),
                    items: [
                      for (final DeliveryZone zone
                          in widget.pharmacy.deliveryZones)
                        DropdownMenuItem(
                          value: zone.area,
                          child: Text('${zone.area} · ${shekel(zone.fee)}'),
                        ),
                    ],
                    onChanged: (value) => setState(() => _area = value),
                    validator: (value) => value == null
                        ? context.tr(
                            'اختر منطقة التوصيل.',
                            'Choose a delivery area.',
                          )
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _address,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: context.tr('العنوان التفصيلي', 'Full address'),
                      border: const OutlineInputBorder(),
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? context.tr(
                            'أدخل عنوان التوصيل.',
                            'Enter the delivery address.',
                          )
                        : null,
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notes,
                  maxLength: 500,
                  decoration: InputDecoration(
                    labelText: context.tr(
                      'ملاحظات للصيدلية (اختياري)',
                      'Notes for the pharmacy (optional)',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          if (needsPrescription)
            SectionCard(
              color: ShifaColors.warningContainer,
              borderColor: ShifaColors.warningContainer,
              child: Row(
                children: [
                  Icon(Icons.description_outlined, color: ShifaColors.warning),
                  const SizedBox(width: ShifaSpacing.sm),
                  Expanded(
                    child: Text(
                      PendingPrescription.instance.coversAny(
                            widget.items.map((i) => i.medicine.id),
                          )
                          ? context.tr(
                              'يحتوي الطلب على دواء يتطلب وصفة. سنرفق الوصفة التي قرأتها بهذا الطلب تلقائيًا لتراجعها الصيدلية.',
                              'This order has a medicine that needs a prescription. The prescription you had read will be attached automatically for the pharmacy to review.',
                            )
                          : context.tr(
                              'يحتوي الطلب على دواء يتطلب وصفة. بعد إرسال الطلب سيُطلب منك رفع الوصفة لتراجعها الصيدلية.',
                              'This order has a medicine that needs a prescription. After sending it you will be asked to upload the prescription for the pharmacy to review.',
                            ),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: ShifaColors.textPrimary,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          SectionCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(
                Icons.payments_outlined,
                color: ShifaColors.primary,
              ),
              title: Text(
                context.tr(
                  'الدفع نقدًا عند الاستلام',
                  'Pay in cash when you receive it',
                ),
              ),
              subtitle: Text(
                context.tr(
                  'الدفع الإلكتروني غير متاح بعد.',
                  'Online payment is not available yet.',
                ),
              ),
            ),
          ),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.tr('ملخص الطلب', 'Summary'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: ShifaColors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                for (final item in widget.items)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      bottom: ShifaSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${item.medicine.name} × ${item.quantity}',
                          ),
                        ),
                        Text(shekel(item.lineTotal)),
                      ],
                    ),
                  ),
                const Divider(),
                if (_fulfillment == 'delivery')
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.tr('رسوم التوصيل', 'Delivery fee'),
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: ShifaColors.textSecondary),
                        ),
                      ),
                      Text(_area == null ? '—' : shekel(_fee)),
                    ],
                  ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('الإجمالي', 'Total'),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: ShifaColors.primaryDark,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    Text(
                      shekel(_itemsTotal + _fee),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: ShifaColors.primaryDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  context.tr(
                    'تتأكد الصيدلية من السعر والتوفر عند استلام الطلب. السعر النهائي هو الذي يظهر في صفحة الطلب.',
                    'The pharmacy checks the price and availability when it receives the order. The final price is the one shown on the order page.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: ShifaColors.textSecondary, height: 1.5),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            onPressed: _submitting ? null : _submit,
            icon: _submitting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_circle_outline_rounded),
            label: Text(
              _submitting
                  ? context.tr('جارٍ إرسال الطلب...', 'Sending the order...')
                  : context.tr('إرسال الطلب', 'Send the order'),
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(ShifaSizes.touchTarget),
            ),
          ),
        ],
      ),
    );
  }
}
