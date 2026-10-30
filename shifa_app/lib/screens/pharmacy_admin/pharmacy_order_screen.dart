import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/json_helpers.dart';
import '../../models/order.dart';
import '../../services/admin_api.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin_widgets.dart';
import '../../widgets/common_widgets.dart';

/// One order as the pharmacy sees it: items, prescriptions to review, and the next steps.
class PharmacyOrderScreen extends StatelessWidget {
  const PharmacyOrderScreen({super.key, required this.orderId});

  final int orderId;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(context.tr('طلب رقم $orderId', 'Order #$orderId')),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
    ),
    body: Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: AuthGate(
            roles: const {'pharmacy_admin'},
            builder: (context) => AsyncSection<OrderDetail>(
              load: () => PharmacyAdminApi.order(orderId),
              builder: (context, order, reload) => _Body(order: order, reload: reload),
            ),
          ),
        ),
      ),
    ),
  );
}

String _actionLabel(BuildContext context, String status) => switch (status) {
  'confirmed' => context.tr('تأكيد الطلب', 'Confirm the order'),
  'preparing' => context.tr('بدء التجهيز', 'Start preparing'),
  'ready' => context.tr('جاهز للاستلام', 'Ready for pickup'),
  'out_for_delivery' => context.tr('خرج للتوصيل', 'Out for delivery'),
  'completed' => context.tr('تم التسليم', 'Handed over'),
  'rejected' => context.tr('رفض الطلب', 'Reject the order'),
  _ => status,
};

class _Body extends StatefulWidget {
  const _Body({required this.order, required this.reload});

  final OrderDetail order;
  final Future<void> Function() reload;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  bool _busy = false;

  OrderDetail get order => widget.order;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) await widget.reload();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _move(String status) async {
    if (status == 'rejected') {
      final ok = await confirmAction(
        context,
        title: context.tr('رفض الطلب', 'Reject the order'),
        message: context.tr('سيُبلَّغ المريض برفض الطلب. متابعة؟', 'The patient will see that the order was rejected. Continue?'),
        confirmLabel: context.tr('رفض الطلب', 'Reject the order'),
      );
      if (!ok || !mounted) return;
    }
    await _run(() => PharmacyAdminApi.setStatus(order.id, status));
  }

  Future<void> _review(PrescriptionInfo prescription, {required bool approve}) async {
    String? note;
    if (!approve) {
      note = await askForText(
        context,
        title: context.tr('سبب رفض الوصفة', 'Reason for rejecting the prescription'),
        label: context.tr('اكتب السبب ليراه المريض', 'Write the reason the patient will see'),
        required: true,
        confirmLabel: context.tr('رفض الوصفة', 'Reject prescription'),
      );
      if (note == null || !mounted) return;
    }
    await _run(() => PharmacyAdminApi.reviewPrescription(order.id, prescription.id, approve: approve, note: note));
  }

  Future<void> _view(PrescriptionInfo prescription) => showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(prescription.originalName, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Flexible(
                child: FutureBuilder(
                  future: OrdersApi.prescriptionFile(prescription.id),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) return const CircularProgressIndicator();
                    if (snapshot.hasError) return Text(errorText(context, snapshot.error!));
                    return InteractiveViewer(child: Image.memory(snapshot.data!));
                  },
                ),
              ),
              TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(dialogContext.tr('إغلاق', 'Close'))),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PageHeading(
        title: context.tr('طلب رقم ${order.id}', 'Order #${order.id}'),
        subtitle: formatDateTime(order.createdAt),
        trailing: StatusChip(label: orderStatusLabel(context, order.status), color: orderStatusColor(order.status)),
      ),
      SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Info(Icons.person_outline_rounded, context.tr('المريض', 'Patient'), order.customerName),
            _Info(
              order.isDelivery ? Icons.delivery_dining_outlined : Icons.storefront_outlined,
              context.tr('الاستلام', 'Fulfilment'),
              order.isDelivery ? context.tr('توصيل', 'Delivery') : context.tr('استلام من الصيدلية', 'Pickup'),
            ),
            if (order.isDelivery) ...[
              _Info(Icons.map_outlined, context.tr('المنطقة', 'Area'), order.deliveryArea ?? ''),
              _Info(Icons.home_outlined, context.tr('العنوان', 'Address'), order.deliveryAddress ?? ''),
            ],
            if (order.notes != null) _Info(Icons.notes_rounded, context.tr('ملاحظات', 'Notes'), order.notes!),
          ],
        ),
      ),
      SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.tr('الأدوية', 'Medicines'), style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            for (final item in order.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item.name} · ${item.strength} × ${item.quantity}${item.requiresPrescription ? '  ℞' : ''}',
                      ),
                    ),
                    Text(shekel(item.lineTotal), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            const Divider(),
            if (order.isDelivery)
              Row(
                children: [
                  Expanded(child: Text(context.tr('رسوم التوصيل', 'Delivery fee'), style: const TextStyle(color: shifaMuted))),
                  Text(shekel(order.deliveryFee)),
                ],
              ),
            Row(
              children: [
                Expanded(child: Text(context.tr('الإجمالي', 'Total'), style: const TextStyle(color: shifaDeepGreen, fontWeight: FontWeight.w800))),
                Text(shekel(order.total), style: const TextStyle(color: shifaDeepGreen, fontWeight: FontWeight.w800, fontSize: 17)),
              ],
            ),
          ],
        ),
      ),
      if (order.prescriptions.isNotEmpty || order.needsPrescription)
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(context.tr('الوصفات', 'Prescriptions'), style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              if (order.prescriptions.isEmpty)
                Text(
                  context.tr('لم يرفع المريض وصفة بعد.', 'The patient has not uploaded a prescription yet.'),
                  style: const TextStyle(color: shifaMuted),
                ),
              for (final p in order.prescriptions)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FBF9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE8EFEB)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(p.originalName, style: const TextStyle(fontWeight: FontWeight.w600))),
                          StatusChip(
                            label: prescriptionStatusLabel(context, p.status),
                            color: p.status == 'approved'
                                ? const Color(0xFF116B4A)
                                : p.status == 'rejected'
                                ? const Color(0xFFB3463A)
                                : const Color(0xFF9B5727),
                          ),
                        ],
                      ),
                      if (p.reviewNote != null) Text(p.reviewNote!, style: const TextStyle(color: shifaMuted)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (p.isImage)
                            OutlinedButton.icon(
                              onPressed: () => _view(p),
                              icon: const Icon(Icons.visibility_outlined, size: 18),
                              label: Text(context.tr('عرض', 'View')),
                            ),
                          if (p.status == 'pending') ...[
                            FilledButton.icon(
                              onPressed: _busy ? null : () => _review(p, approve: true),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: Text(context.tr('موافقة', 'Approve')),
                            ),
                            OutlinedButton.icon(
                              onPressed: _busy ? null : () => _review(p, approve: false),
                              icon: const Icon(Icons.close_rounded, size: 18),
                              label: Text(context.tr('رفض', 'Reject')),
                              style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFB3463A)),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      if (order.nextStatuses.isNotEmpty)
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('الخطوة التالية', 'Next step'), style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final status in order.nextStatuses)
                    status == 'rejected'
                        ? OutlinedButton.icon(
                            onPressed: _busy ? null : () => _move(status),
                            icon: const Icon(Icons.block_rounded, size: 18),
                            label: Text(_actionLabel(context, status)),
                            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFB3463A)),
                          )
                        : FilledButton.icon(
                            onPressed: _busy ? null : () => _move(status),
                            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                            label: Text(_actionLabel(context, status)),
                          ),
                ],
              ),
              if (order.status == 'pending')
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    context.tr(
                      'عند تأكيد الطلب تُخصم الكمية من مخزونك إن كنت تسجّل الكميات.',
                      'When you confirm the order, the quantity is taken from your stock if you track quantities.',
                    ),
                    style: const TextStyle(color: shifaMuted, fontSize: 12.5),
                  ),
                ),
            ],
          ),
        ),
      if (order.rating != null)
        SectionCard(
          child: Row(
            children: [
              StarRating(stars: order.rating!.stars.toDouble()),
              const SizedBox(width: 10),
              Expanded(child: Text(order.rating!.comment ?? '', style: const TextStyle(height: 1.5))),
            ],
          ),
        ),
    ],
  );
}

class _Info extends StatelessWidget {
  const _Info(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: shifaGreen),
        const SizedBox(width: 8),
        SizedBox(width: 90, child: Text(label, style: const TextStyle(color: shifaMuted))),
        Expanded(child: Text(value, style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w600))),
      ],
    ),
  );
}
