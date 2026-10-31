import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/json_helpers.dart';
import '../../models/order.dart';
import '../../services/file_choice.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// One order: progress, items, prescription upload, cancel and rating.
class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final int orderId;

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('تفاصيل الطلب', 'Order details'),
    selectedIndex: 8,
    child: AuthGate(
      roles: const {'patient'},
      builder: (context) => AsyncSection<OrderDetail>(
        load: () => OrdersApi.get(orderId),
        builder: (context, order, reload) =>
            _OrderBody(order: order, reload: reload),
      ),
    ),
  );
}

class _OrderBody extends StatefulWidget {
  const _OrderBody({required this.order, required this.reload});

  final OrderDetail order;
  final Future<void> Function() reload;

  @override
  State<_OrderBody> createState() => _OrderBodyState();
}

class _OrderBodyState extends State<_OrderBody> {
  bool _busy = false;

  OrderDetail get order => widget.order;

  /// Runs an action, shows a spinner state, reports errors and refreshes the order.
  Future<void> _run(Future<void> Function() action, {String? done}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      if (done != null) showMessage(context, done);
      await widget.reload();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final ok = await confirmAction(
      context,
      title: context.tr('إلغاء الطلب', 'Cancel the order'),
      message: context.tr(
        'هل تريد إلغاء هذا الطلب؟',
        'Do you want to cancel this order?',
      ),
      confirmLabel: context.tr('نعم، ألغِ الطلب', 'Yes, cancel it'),
    );
    if (!ok || !mounted) return;
    await _run(
      () => OrdersApi.cancel(order.id),
      done: context.tr('تم إلغاء الطلب.', 'The order was cancelled.'),
    );
  }

  Future<void> _upload() async {
    final ChosenFile? file;
    try {
      file = await FileChoice.pick(allowPdf: true);
    } catch (error) {
      if (mounted) showError(context, error);
      return;
    }
    if (file == null || !mounted) return;
    await _run(
      () => OrdersApi.uploadPrescription(
        order.id,
        bytes: file!.bytes,
        filename: file.name,
      ),
      done: context.tr(
        'تم رفع الوصفة وبانتظار مراجعة الصيدلية.',
        'Prescription uploaded. The pharmacy will review it.',
      ),
    );
  }

  Future<void> _viewPrescription(PrescriptionInfo prescription) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  prescription.originalName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: FutureBuilder(
                    future: OrdersApi.prescriptionFile(prescription.id),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Padding(
                          padding: EdgeInsets.all(30),
                          child: CircularProgressIndicator(),
                        );
                      }
                      if (snapshot.hasError) {
                        return Text(errorText(context, snapshot.error!));
                      }
                      return InteractiveViewer(
                        child: Image.memory(snapshot.data!),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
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
  }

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
      _ProgressCard(order: order),
      _InfoCard(order: order),
      _ItemsCard(order: order),
      if (order.items.any((i) => i.requiresPrescription) ||
          order.prescriptions.isNotEmpty)
        _PrescriptionCard(
          order: order,
          busy: _busy,
          onUpload: _upload,
          onView: _viewPrescription,
        ),
      if (order.status == 'completed')
        _RatingCard(order: order, reload: widget.reload),
      if (order.canCancel)
        OutlinedButton.icon(
          onPressed: _busy ? null : _cancel,
          icon: const Icon(Icons.cancel_outlined),
          label: Text(context.tr('إلغاء الطلب', 'Cancel the order')),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFB3463A),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
    ],
  );
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.order});

  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final tracking = orderTrackingState(
      status: order.status,
      delivery: order.isDelivery,
    );
    if (tracking.kind == OrderTrackingKind.rejected ||
        tracking.kind == OrderTrackingKind.cancelled) {
      final color = orderStatusColor(order.status);
      return SectionCard(
        color: color.withValues(alpha: 0.07),
        borderColor: color.withValues(alpha: 0.3),
        child: Row(
          children: [
            Icon(Icons.info_outline_rounded, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                tracking.kind == OrderTrackingKind.rejected
                    ? context.tr(
                        'رفضت الصيدلية هذا الطلب. يمكنك طلب الدواء من صيدلية أخرى.',
                        'The pharmacy rejected this order. You can order from another pharmacy.',
                      )
                    : context.tr(
                        'تم إلغاء هذا الطلب.',
                        'This order was cancelled.',
                      ),
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final steps = orderSteps(delivery: order.isDelivery);
    final currentStage = tracking.currentStageIndex;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('تقدّم الطلب', 'Order progress'),
            style: const TextStyle(
              color: shifaInk,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          if (tracking.kind == OrderTrackingKind.unexpected)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                context.tr(
                  'تعذّر عرض مراحل الطلب للحالة غير المتوقعة: ${order.status.isEmpty ? 'غير معروفة' : order.status}',
                  'Progress is unavailable for the unexpected order status: ${order.status.isEmpty ? 'unknown' : order.status}',
                ),
                style: const TextStyle(color: shifaMuted),
              ),
            ),
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Icon(
                    i < (currentStage ?? -1)
                        ? Icons.check_circle_rounded
                        : i == currentStage && currentStage == steps.length - 1
                        ? Icons.check_circle_rounded
                        : i == currentStage
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 22,
                    color:
                        currentStage != null && i < currentStage ||
                            currentStage == steps.length - 1 &&
                                i == currentStage
                        ? shifaGreen
                        : i == currentStage
                        ? const Color(0xFF2F6F9B)
                        : const Color(0xFFC5D1CB),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    orderStatusLabel(context, steps[i]),
                    style: TextStyle(
                      color: currentStage == null
                          ? shifaMuted
                          : i <= currentStage
                          ? shifaInk
                          : shifaMuted,
                      fontWeight: i == currentStage
                          ? FontWeight.w800
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          if (tracking.kind == OrderTrackingKind.awaitingPrescription)
            Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF5E8),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                context.tr(
                  'الطلب ينتظر رفع الوصفة الطبية ومراجعتها قبل أن تبدأ الصيدلية بتجهيزه.',
                  'The order is waiting for your prescription to be uploaded and reviewed before the pharmacy starts preparing it.',
                ),
                style: const TextStyle(color: Color(0xFF74551F), height: 1.5),
              ),
            ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.order});

  final OrderDetail order;

  Widget _row(
    BuildContext context,
    IconData icon,
    String label,
    String value, {
    VoidCallback? onTap,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: InkWell(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: shifaGreen),
          const SizedBox(width: 10),
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(color: shifaMuted)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: onTap == null ? shifaInk : shifaDeepGreen,
                fontWeight: FontWeight.w700,
                decoration: onTap == null ? null : TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      children: [
        _row(
          context,
          Icons.local_pharmacy_outlined,
          context.tr('الصيدلية', 'Pharmacy'),
          order.pharmacyName,
          onTap: () => Navigator.of(context).pushNamed(
            AppRoutes.patientPharmacyDetail,
            arguments: order.pharmacyId,
          ),
        ),
        _row(
          context,
          order.isDelivery
              ? Icons.delivery_dining_outlined
              : Icons.storefront_outlined,
          context.tr('طريقة الاستلام', 'Fulfilment'),
          order.isDelivery
              ? context.tr('توصيل', 'Delivery')
              : context.tr('استلام من الصيدلية', 'Pickup at the pharmacy'),
        ),
        if (order.isDelivery) ...[
          _row(
            context,
            Icons.map_outlined,
            context.tr('منطقة التوصيل', 'Delivery area'),
            order.deliveryArea ?? '',
          ),
          _row(
            context,
            Icons.home_outlined,
            context.tr('العنوان', 'Address'),
            order.deliveryAddress ?? '',
          ),
        ],
        if (order.notes != null)
          _row(
            context,
            Icons.notes_rounded,
            context.tr('ملاحظات', 'Notes'),
            order.notes!,
          ),
      ],
    ),
  );
}

class _ItemsCard extends StatelessWidget {
  const _ItemsCard({required this.order});

  final OrderDetail order;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('الأدوية', 'Medicines'),
          style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        for (final item in order.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: const TextStyle(
                          color: shifaInk,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${item.strength} · ${shekel(item.unitPrice)} × ${item.quantity}',
                        style: const TextStyle(
                          color: shifaMuted,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  shekel(item.lineTotal),
                  style: const TextStyle(
                    color: shifaInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        const Divider(),
        if (order.isDelivery)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('رسوم التوصيل', 'Delivery fee'),
                    style: const TextStyle(color: shifaMuted),
                  ),
                ),
                Text(shekel(order.deliveryFee)),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('الإجمالي', 'Total'),
                  style: const TextStyle(
                    color: shifaDeepGreen,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
              Text(
                shekel(order.total),
                style: const TextStyle(
                  color: shifaDeepGreen,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _PrescriptionCard extends StatelessWidget {
  const _PrescriptionCard({
    required this.order,
    required this.busy,
    required this.onUpload,
    required this.onView,
  });

  final OrderDetail order;
  final bool busy;
  final VoidCallback onUpload;
  final ValueChanged<PrescriptionInfo> onView;

  Color _color(String status) => switch (status) {
    'approved' => const Color(0xFF116B4A),
    'rejected' => const Color(0xFFB3463A),
    _ => const Color(0xFF9B5727),
  };

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.description_outlined, color: shifaGreen),
            const SizedBox(width: 8),
            Text(
              context.tr('الوصفة الطبية', 'Prescription'),
              style: const TextStyle(
                color: shifaInk,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          order.needsPrescription
              ? context.tr(
                  'يحتوي طلبك على دواء يتطلب وصفة. ارفع صورة واضحة للوصفة (JPG أو PNG أو PDF، حتى 5 ميغابايت) لتراجعها الصيدلية.',
                  'Your order has a medicine that needs a prescription. Upload a clear photo of it (JPG, PNG or PDF, up to 5 MB) for the pharmacy to review.',
                )
              : context.tr(
                  'الوصفات المرفوعة لهذا الطلب:',
                  'Prescriptions uploaded for this order:',
                ),
          style: const TextStyle(color: shifaMuted, height: 1.5),
        ),
        const SizedBox(height: 10),
        for (final prescription in order.prescriptions)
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
                    Expanded(
                      child: Text(
                        prescription.originalName,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    StatusChip(
                      label: prescriptionStatusLabel(
                        context,
                        prescription.status,
                      ),
                      color: _color(prescription.status),
                    ),
                  ],
                ),
                if (prescription.reviewNote != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    context.tr('ملاحظة الصيدلية: ', 'Pharmacy note: ') +
                        prescription.reviewNote!,
                    style: TextStyle(
                      color: _color(prescription.status),
                      height: 1.4,
                    ),
                  ),
                ],
                if (prescription.isImage)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: () => onView(prescription),
                      icon: const Icon(Icons.visibility_outlined, size: 18),
                      label: Text(context.tr('عرض الصورة', 'View image')),
                    ),
                  ),
              ],
            ),
          ),
        if (order.needsPrescription && !order.hasPendingPrescription)
          FilledButton.icon(
            onPressed: busy ? null : onUpload,
            icon: const Icon(Icons.upload_file_rounded),
            label: Text(
              order.prescriptions.isEmpty
                  ? context.tr('رفع الوصفة', 'Upload prescription')
                  : context.tr('رفع وصفة جديدة', 'Upload a new prescription'),
            ),
          ),
      ],
    ),
  );
}

class _RatingCard extends StatefulWidget {
  const _RatingCard({required this.order, required this.reload});

  final OrderDetail order;
  final Future<void> Function() reload;

  @override
  State<_RatingCard> createState() => _RatingCardState();
}

class _RatingCardState extends State<_RatingCard> {
  final _comment = TextEditingController();
  int _stars = 0;
  bool _editing = false;
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  void _startEditing() {
    final rating = widget.order.rating;
    setState(() {
      _editing = true;
      _stars = rating?.stars ?? 0;
      _comment.text = rating?.comment ?? '';
    });
  }

  Future<void> _save() async {
    if (_stars < 1) {
      showMessage(
        context,
        context.tr(
          'اختر عدد النجوم أولًا.',
          'Choose the number of stars first.',
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await OrdersApi.rate(
        widget.order.id,
        stars: _stars,
        comment: _comment.text.trim(),
      );
      if (!mounted) return;
      showMessage(
        context,
        context.tr('شكرًا على تقييمك.', 'Thank you for your rating.'),
      );
      setState(() => _editing = false);
      await widget.reload();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    setState(() => _busy = true);
    try {
      await OrdersApi.deleteRating(widget.order.id);
      if (mounted) await widget.reload();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rating = widget.order.rating;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('تقييم الصيدلية', 'Rate the pharmacy'),
            style: const TextStyle(
              color: shifaInk,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          if (rating != null && !_editing) ...[
            Row(
              children: [
                StarRating(stars: rating.stars.toDouble(), size: 24),
                const SizedBox(width: 8),
                Text(
                  context.tr('تقييمك', 'Your rating'),
                  style: const TextStyle(color: shifaMuted),
                ),
              ],
            ),
            if (rating.comment != null) ...[
              const SizedBox(height: 8),
              Text(rating.comment!, style: const TextStyle(height: 1.5)),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: _busy ? null : _startEditing,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(context.tr('تعديل', 'Edit')),
                ),
                TextButton.icon(
                  onPressed: _busy ? null : _delete,
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: Text(context.tr('حذف التقييم', 'Delete rating')),
                ),
              ],
            ),
          ] else if (!_editing && rating == null) ...[
            Text(
              context.tr(
                'كيف كانت تجربتك مع هذه الصيدلية؟',
                'How was your experience with this pharmacy?',
              ),
              style: const TextStyle(color: shifaMuted),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: _startEditing,
                icon: const Icon(Icons.star_outline_rounded),
                label: Text(context.tr('أضف تقييمًا', 'Add a rating')),
              ),
            ),
          ] else ...[
            StarRating(
              stars: _stars.toDouble(),
              size: 34,
              onChanged: (v) => setState(() => _stars = v),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _comment,
              maxLength: 500,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: context.tr('تعليق (اختياري)', 'Comment (optional)'),
                border: const OutlineInputBorder(),
              ),
            ),
            Row(
              children: [
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: Text(context.tr('حفظ التقييم', 'Save rating')),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() => _editing = false),
                  child: Text(context.tr('تراجع', 'Cancel')),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
