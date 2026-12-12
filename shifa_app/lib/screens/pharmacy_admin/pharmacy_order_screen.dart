import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import '../../l10n/app_locale.dart';
import '../../models/json_helpers.dart';
import '../../models/order.dart';
import '../../services/admin_api.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin/admin_ui.dart';
import '../../widgets/admin_widgets.dart';
import '../../widgets/common_widgets.dart';

typedef PrescriptionPdfDocumentLoader = Future<PdfDocument> Function(
  Uint8List bytes,
);
typedef PrescriptionPdfViewerBuilder = Widget Function(
  BuildContext context,
  PdfControllerPinch controller,
);

/// One order as the pharmacy sees it: items, prescriptions to review, and the next steps.
class PharmacyOrderScreen extends StatelessWidget {
  const PharmacyOrderScreen({
    super.key,
    required this.orderId,
    this.pdfDocumentLoader,
    this.pdfViewerBuilder,
  });

  final int orderId;
  final PrescriptionPdfDocumentLoader? pdfDocumentLoader;
  final PrescriptionPdfViewerBuilder? pdfViewerBuilder;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(context.tr('طلب رقم $orderId', 'Order #$orderId')),
      backgroundColor: ShifaColors.surface,
      surfaceTintColor: ShifaColors.surface,
    ),
    backgroundColor: ShifaColors.background,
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
              builder: (context, order, reload) => _Body(
                order: order,
                reload: reload,
                pdfDocumentLoader: pdfDocumentLoader,
                pdfViewerBuilder: pdfViewerBuilder,
              ),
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

bool _isPdfPrescription(PrescriptionInfo prescription) =>
    prescription.mimeType.trim().toLowerCase() == 'application/pdf';

bool _canPreviewPrescription(PrescriptionInfo prescription) =>
    prescription.isImage || _isPdfPrescription(prescription);

class _Body extends StatefulWidget {
  const _Body({
    required this.order,
    required this.reload,
    required this.pdfDocumentLoader,
    required this.pdfViewerBuilder,
  });

  final OrderDetail order;
  final Future<void> Function() reload;
  final PrescriptionPdfDocumentLoader? pdfDocumentLoader;
  final PrescriptionPdfViewerBuilder? pdfViewerBuilder;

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

  Future<void> _view(PrescriptionInfo prescription) =>
      _isPdfPrescription(prescription)
      ? showDialog<void>(
          context: context,
          builder: (_) => _PdfPrescriptionDialog(
            prescription: prescription,
            documentLoader: widget.pdfDocumentLoader ?? PdfDocument.openData,
            viewerBuilder: widget.pdfViewerBuilder,
          ),
        )
      : _viewImage(prescription);

  Future<void> _viewImage(PrescriptionInfo prescription) => showDialog<void>(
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
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const CircularProgressIndicator();
                    }
                    if (snapshot.hasError) {
                      return Text(errorText(context, snapshot.error!));
                    }
                    return InteractiveViewer(
                      child: Image.memory(
                        snapshot.data!,
                        errorBuilder: (context, error, stackTrace) => Text(
                          context.tr(
                            'تعذر عرض ملف الصورة. قد يكون الملف تالفًا.',
                            'The image could not be displayed. The file may be damaged.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  },
                ),
              ),
              TextButton(
                key: const Key('prescription-viewer-close'),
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
      AdminPageHeader(
        title: context.tr('طلب رقم ${order.id}', 'Order #${order.id}'),
        subtitle: formatDateTime(order.createdAt),
        actions: [
          StatusChip(
            label: orderStatusLabel(context, order.status),
            color: orderStatusColor(order.status),
          ),
        ],
      ),
      _Progress(status: order.status, delivery: order.isDelivery),
      AdminPanel(
        title: context.tr('الزبون والاستلام', 'Customer and fulfilment'),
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
            if (order.cancelReason != null)
              _Info(
                Icons.cancel_outlined,
                context.tr('ألغته إدارة المنصة', 'Cancelled by the platform'),
                order.cancelReason!,
              ),
          ],
        ),
      ),
      AdminPanel(
        title: context.tr('الأدوية', 'Medicines'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
        AdminPanel(
          title: context.tr('الوصفات', 'Prescriptions'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (order.prescriptions.isEmpty)
                Text(
                  context.tr(
                    'لم يرفع المريض وصفة بعد.',
                    'The patient has not uploaded a prescription yet.',
                  ),
                  style: TextStyle(color: ShifaColors.textSecondary),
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
                          style: TextStyle(color: ShifaColors.textSecondary),
                        ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: ShifaSpacing.sm,
                        runSpacing: ShifaSpacing.xs,
                        children: [
                          if (_canPreviewPrescription(p))
                            OutlinedButton.icon(
                              onPressed: () => _view(p),
                              icon: Icon(
                                _isPdfPrescription(p)
                                    ? Icons.picture_as_pdf_outlined
                                    : Icons.visibility_outlined,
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
                      if (!_canPreviewPrescription(p))
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            top: ShifaSpacing.xs,
                          ),
                          child: Text(
                            context.tr(
                              'صيغة ملف الوصفة غير مدعومة للعرض.',
                              'This prescription file format cannot be previewed.',
                            ),
                            style: TextStyle(color: ShifaColors.textSecondary),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      if (order.nextStatuses.isNotEmpty)
        AdminPanel(
          title: context.tr('الخطوة التالية', 'Next step'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                    style: TextStyle(color: ShifaColors.textSecondary),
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

class _PdfPrescriptionDialog extends StatefulWidget {
  const _PdfPrescriptionDialog({
    required this.prescription,
    required this.documentLoader,
    required this.viewerBuilder,
  });

  final PrescriptionInfo prescription;
  final PrescriptionPdfDocumentLoader documentLoader;
  final PrescriptionPdfViewerBuilder? viewerBuilder;

  @override
  State<_PdfPrescriptionDialog> createState() => _PdfPrescriptionDialogState();
}

class _PdfPrescriptionDialogState extends State<_PdfPrescriptionDialog> {
  late final Future<Uint8List> _fileFuture;
  Future<PdfDocument>? _documentFuture;
  PdfDocument? _document;
  PdfControllerPinch? _controller;
  bool _disposed = false;
  bool _documentCloseStarted = false;

  @override
  void initState() {
    super.initState();
    _fileFuture = OrdersApi.prescriptionFile(widget.prescription.id);
  }

  @override
  void dispose() {
    _disposed = true;
    _controller?.dispose();
    _controller = null;
    final document = _document;
    if (document != null) {
      unawaited(_closeDocument(document).catchError((_) {}));
    } else if (_documentFuture case final pending?) {
      unawaited(
        pending.then<void>(
          _closeDocument,
          onError: (Object _, StackTrace _) {},
        ),
      );
    }
    super.dispose();
  }

  Future<PdfDocument> _openDocument(Uint8List bytes) =>
      _documentFuture ??= _openDocumentOnce(bytes);

  Future<PdfDocument> _openDocumentOnce(Uint8List bytes) async {
    final document = await widget.documentLoader(bytes);
    if (_disposed) {
      await _closeDocument(document);
      throw StateError('The prescription viewer was closed while loading.');
    }
    _document = document;
    return document;
  }

  Future<void> _closeDocument(PdfDocument document) async {
    if (_documentCloseStarted) return;
    _documentCloseStarted = true;
    if (!document.isClosed) await document.close();
  }

  bool _hasPdfHeader(Uint8List bytes) {
    if (bytes.length < 5) return false;
    final lastOffset = bytes.length - 5 < 1024 ? bytes.length - 5 : 1024;
    for (var i = 0; i <= lastOffset; i++) {
      if (bytes[i] == 0x25 &&
          bytes[i + 1] == 0x50 &&
          bytes[i + 2] == 0x44 &&
          bytes[i + 3] == 0x46 &&
          bytes[i + 4] == 0x2d) {
        return true;
      }
    }
    return false;
  }

  Widget _message(BuildContext context, String message) => Center(
    child: Padding(
      padding: const EdgeInsets.all(ShifaSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline, color: ShifaColors.error, size: 32),
          const SizedBox(height: ShifaSpacing.sm),
          Text(
            message,
            key: const Key('prescription-file-error-message'),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );

  Widget _buildPdf(BuildContext context, Uint8List bytes) {
    if (!_hasPdfHeader(bytes)) {
      return _message(
        context,
        context.tr(
          'ملف PDF غير صالح أو تالف.',
          'The PDF file is invalid or damaged.',
        ),
      );
    }

    return FutureBuilder<PdfDocument>(
      future: _openDocument(bytes),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _message(
            context,
            context.tr(
              'تعذر فتح ملف PDF. تحقق من سلامة الملف وحاول مرة أخرى.',
              'The PDF could not be opened. Check that the file is valid and try again.',
            ),
          );
        }
        final document = snapshot.data;
        if (document == null || _disposed) return const SizedBox.shrink();

        _controller ??= PdfControllerPinch(
          document: Future<PdfDocument>.value(document),
        );
        final viewerBuilder = widget.viewerBuilder;
        if (viewerBuilder != null) {
          return viewerBuilder(context, _controller!);
        }
        return PdfViewPinch(
          key: const Key('prescription-pdf-viewer'),
          controller: _controller!,
          builders: PdfViewPinchBuilders<DefaultBuilderOptions>(
            options: const DefaultBuilderOptions(),
            documentLoaderBuilder: (_) =>
                const Center(child: CircularProgressIndicator()),
            pageLoaderBuilder: (_) =>
                const Center(child: CircularProgressIndicator()),
            errorBuilder: (context, error) => _message(
              context,
              context.tr(
                'تعذر عرض صفحات ملف PDF.',
                'The PDF pages could not be displayed.',
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.82;
    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 560, maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.max,
            children: [
              Text(
                widget.prescription.originalName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: ShifaSpacing.sm),
              Expanded(
                child: FutureBuilder<Uint8List>(
                  future: _fileFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return _message(
                        context,
                        errorText(context, snapshot.error!),
                      );
                    }
                    final bytes = snapshot.data;
                    if (bytes == null || bytes.isEmpty) {
                      return _message(
                        context,
                        context.tr(
                          'ملف الوصفة فارغ.',
                          'The prescription file is empty.',
                        ),
                      );
                    }
                    return _buildPdf(context, bytes);
                  },
                ),
              ),
              TextButton(
                key: const Key('prescription-viewer-close'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(context.tr('إغلاق', 'Close')),
              ),
            ],
          ),
        ),
      ),
    );
  }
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

/// Where the order is on its way from the prescription to the patient. A
/// rejected or cancelled order has left that path, so nothing is drawn.
class _Progress extends StatelessWidget {
  const _Progress({required this.status, required this.delivery});

  final String status;
  final bool delivery;

  @override
  Widget build(BuildContext context) {
    final steps = [
      if (status == 'awaiting_prescription') 'awaiting_prescription',
      'pending',
      'confirmed',
      'preparing',
      'ready',
      if (delivery) 'out_for_delivery',
      'completed',
    ];
    final current = steps.indexOf(status);
    if (current < 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: ShifaSpacing.md),
      child: Wrap(
        spacing: ShifaSpacing.xs,
        runSpacing: ShifaSpacing.xs,
        children: [
          for (var i = 0; i < steps.length; i++)
            Pill(
              icon: i < current
                  ? Icons.check_circle_rounded
                  : i == current
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: i <= current
                  ? ShifaColors.primaryDark
                  : ShifaColors.textSecondary,
              // The header already names the current step.
              label: i == current
                  ? context.tr('أنت هنا', 'Now')
                  : orderStatusLabel(context, steps[i]),
            ),
        ],
      ),
    );
  }
}
