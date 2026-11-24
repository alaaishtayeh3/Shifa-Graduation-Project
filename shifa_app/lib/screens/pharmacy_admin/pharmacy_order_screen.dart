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
        padding: const EdgeInsets.all(ShifaSpacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: AuthGate(
            roles: const {'pharmacy_admin'},
            builder: (context) => AsyncSection<OrderDetail>(
              load: () => PharmacyAdminApi.order(orderId),
              builder: (context, order, reload) =>
                  _Body(order: order, reload: reload),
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
        message: context.tr(
          'سيُبلَّغ المريض برفض الطلب. متابعة؟',
          'The patient will see that the order was rejected. Continue?',
        ),
        confirmLabel: context.tr('رفض الطلب', 'Reject the order'),
      );
      if (!ok || !mounted) return;
    }
    await _run(() => PharmacyAdminApi.setStatus(order.id, status));
  }

  Future<void> _review(
    PrescriptionInfo prescription, {
    required bool approve,
  }) async {
    String? note;
    if (!approve) {
      note = await askForText(
        context,
        title: context.tr(
          'سبب رفض الوصفة',
          'Reason for rejecting the prescription',
        ),
        label: context.tr(
          'اكتب السبب ليراه المريض',
          'Write the reason the patient will see',
        ),
        required: true,
        confirmLabel: context.tr('رفض الوصفة', 'Reject prescription'),
      );
      if (note == null || !mounted) return;
    }
    await _run(
      () => PharmacyAdminApi.reviewPrescription(
        order.id,
        prescription.id,
        approve: approve,
        note: note,
      ),
    );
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
              Text(
                prescription.originalName,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: ShifaSpacing.sm),
              Flexible(
                child: FutureBuilder(
                  future: OrdersApi.prescriptionFile(prescription.id),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done)
                      return const CircularProgressIndicator();
                    if (snapshot.hasError)
                      return Text(errorText(context, snapshot.error!));
                    return InteractiveViewer(
                      child: Image.memory(snapshot.data!),
                    );
                  },
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(dialogContext.tr('إغلاق', 'Close')),
              ),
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
        trailing: StatusChip(
          label: orderStatusLabel(context, order.status),
          color: orderStatusColor(order.status),
        ),
      ),
      SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Info(
              Icons.person_outline_rounded,
              context.tr('المريض', 'Patient'),
              order.customerName,
            ),
            _Info(
              order.isDelivery
                  ? Icons.delivery_dining_outlined
                  : Icons.storefront_outlined,
              context.tr('الاستلام', 'Fulfilment'),
              order.isDelivery
                  ? context.tr('توصيل', 'Delivery')
                  : context.tr('استلام من الصيدلية', 'Pickup'),
            ),
            if (order.isDelivery) ...[
              _Info(
                Icons.map_outlined,
                context.tr('المنطقة', 'Area'),
                order.deliveryArea ?? '',
              ),
              _Info(
                Icons.home_outlined,
                context.tr('العنوان', 'Address'),
                order.deliveryAddress ?? '',
              ),
            ],
            if (order.notes != null)
              _Info(
                Icons.notes_rounded,
                context.tr('ملاحظات', 'Notes'),
                order.notes!,
              ),
          ],
        ),
      ),
      SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr('الأدوية', 'Medicines'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: ShifaColors.textPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: ShifaSpacing.sm),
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
                    Text(
                      shekel(item.lineTotal),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            const Divider(height: ShifaSpacing.lg),
            if (order.isDelivery)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr('رسوم التوصيل', 'Delivery fee'),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: ShifaColors.textSecondary),
                    ),
                  ),
                  Text(shekel(order.deliveryFee)),
                ],
              ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('الإجمالي', 'Total'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: ShifaColors.primaryDark,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  shekel(order.total),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: ShifaColors.primaryDark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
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
              Text(
                context.tr('الوصفات', 'Prescriptions'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: ShifaColors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: ShifaSpacing.sm),
              if (order.prescriptions.isEmpty)
                Text(
                  context.tr(
                    'لم يرفع المريض وصفة بعد.',
                    'The patient has not uploaded a prescription yet.',
                  ),
                  style: const TextStyle(color: ShifaColors.textSecondary),
                ),
              for (final p in order.prescriptions)
                Container(
                  margin: const EdgeInsetsDirectional.only(
                    bottom: ShifaSpacing.sm,
                  ),
                  padding: const EdgeInsets.all(ShifaSpacing.md),
                  decoration: BoxDecoration(
                    color: ShifaColors.background,
                    borderRadius: BorderRadius.circular(ShifaRadii.control),
                    border: Border.all(color: ShifaColors.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.originalName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          StatusChip(
                            label: prescriptionStatusLabel(context, p.status),
                            color: p.status == 'approved'
                                ? ShifaColors.success
                                : p.status == 'rejected'
                                ? ShifaColors.error
                                : ShifaColors.warning,
                          ),
                        ],
                      ),
                      if (p.reviewNote != null)
                        Text(
                          p.reviewNote!,
                          style: const TextStyle(
                            color: ShifaColors.textSecondary,
                          ),
                        ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: ShifaSpacing.sm,
                        runSpacing: ShifaSpacing.xs,
                        children: [
                          if (p.isImage)
                            OutlinedButton.icon(
                              onPressed: () => _view(p),
                              icon: const Icon(
                                Icons.visibility_outlined,
                                size: 18,
                              ),
                              label: Text(context.tr('عرض', 'View')),
                            ),
                          if (p.status == 'pending') ...[
                            FilledButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => _review(p, approve: true),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: Text(context.tr('موافقة', 'Approve')),
                            ),
                            OutlinedButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => _review(p, approve: false),
                              icon: const Icon(Icons.close_rounded, size: 18),
                              label: Text(context.tr('رفض', 'Reject')),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: ShifaColors.error,
                              ),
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
              Text(
                context.tr('الخطوة التالية', 'Next step'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: ShifaColors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: ShifaSpacing.sm),
              Wrap(
                spacing: ShifaSpacing.sm,
                runSpacing: ShifaSpacing.sm,
                children: [
                  for (final status in order.nextStatuses)
                    status == 'rejected'
                        ? OutlinedButton.icon(
                            onPressed: _busy ? null : () => _move(status),
                            icon: const Icon(Icons.block_rounded, size: 18),
                            label: Text(_actionLabel(context, status)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: ShifaColors.error,
                            ),
                          )
                        : FilledButton.icon(
                            onPressed: _busy ? null : () => _move(status),
                            icon: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                            ),
                            label: Text(_actionLabel(context, status)),
                          ),
                ],
              ),
              if (order.status == 'pending')
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    top: ShifaSpacing.sm,
                  ),
                  child: Text(
                    context.tr(
                      'عند تأكيد الطلب تُخصم الكمية من مخزونك إن كنت تسجّل الكميات.',
                      'When you confirm the order, the quantity is taken from your stock if you track quantities.',
                    ),
                    style: const TextStyle(color: ShifaColors.textSecondary),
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
              Expanded(
                child: Text(
                  order.rating!.comment ?? '',
                  style: const TextStyle(height: 1.5),
                ),
              ),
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
    padding: const EdgeInsetsDirectional.only(bottom: ShifaSpacing.sm),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final labelText = Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: ShifaColors.textSecondary),
        );
        final valueText = Text(
          value,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: ShifaColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        );
        if (constraints.maxWidth < 420) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: ShifaColors.primary),
              const SizedBox(width: ShifaSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    labelText,
                    const SizedBox(height: ShifaSpacing.xs),
                    valueText,
                  ],
                ),
              ),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: ShifaColors.primary),
            const SizedBox(width: ShifaSpacing.sm),
            SizedBox(width: 110, child: labelText),
            Expanded(child: valueText),
          ],
        );
      },
    ),
  );
}
