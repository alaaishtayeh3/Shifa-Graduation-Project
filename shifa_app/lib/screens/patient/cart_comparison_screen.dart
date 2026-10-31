import 'package:flutter/material.dart';

import '../../models/cart_item.dart';
import '../../models/medicine.dart';
import '../../l10n/app_locale.dart';
import '../../services/api_client.dart';
import '../../theme_tokens.dart';
import '../../widgets/async_states.dart';
import '../../widgets/navigation/patient_shell.dart';

class CartComparisonScreen extends StatefulWidget {
  const CartComparisonScreen({
    super.key,
    required this.items,
    this.previewOffers,
    this.previewError = false,
    this.previewDelay = const Duration(milliseconds: 650),
  });

  final List<CartItem> items;
  final Map<String, List<Map<String, dynamic>>>? previewOffers;
  final bool previewError;
  final Duration previewDelay;

  @override
  State<CartComparisonScreen> createState() => _CartComparisonScreenState();
}

class _CartComparisonScreenState extends State<CartComparisonScreen> {
  late final List<_RequestedMedicine> _requestedMedicines;
  late Future<List<_MedicineOfferResult>> _offers;

  @override
  void initState() {
    super.initState();
    _requestedMedicines = _mergeQuantities(widget.items);
    _offers = _loadOffers();
  }

  List<_RequestedMedicine> _mergeQuantities(List<CartItem> items) {
    final byMedicineId = <String, _RequestedMedicine>{};
    for (final item in items) {
      final existing = byMedicineId[item.medicine.id];
      if (existing == null) {
        byMedicineId[item.medicine.id] = _RequestedMedicine(
          medicine: item.medicine,
          quantity: item.quantity,
        );
      } else {
        existing.quantity += item.quantity;
      }
    }
    return byMedicineId.values.toList();
  }

  Future<List<_MedicineOfferResult>> _loadOffers() {
    final mockOffers = widget.previewOffers;
    if (mockOffers != null) {
      return Future<void>.delayed(widget.previewDelay).then((_) {
        if (widget.previewError) {
          throw StateError('Preview-only simulated failure');
        }
        return _requestedMedicines
            .map(
              (requested) => _MedicineOfferResult(
                requested: requested,
                offers: (mockOffers[requested.medicine.id] ?? const [])
                    .map(_OfferPreview.fromJson)
                    .toList(),
              ),
            )
            .toList();
      });
    }
    return Future.wait(
      _requestedMedicines.map((requested) async {
        try {
          final rows = await ApiClient.fetchOfferRows(requested.medicine.id);
          return _MedicineOfferResult(
            requested: requested,
            offers: rows.map(_OfferPreview.fromJson).toList(),
          );
        } catch (_) {
          return _MedicineOfferResult(requested: requested, error: true);
        }
      }),
    );
  }

  void _retry() {
    setState(() {
      _offers = _loadOffers();
    });
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('مقارنة تكلفة القائمة', 'Compare list prices'),
    selectedIndex: 7,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('مقارنة تكلفة القائمة', 'Compare list prices'),
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        _ComparisonNotice(),
        const SizedBox(height: 18),
        if (_requestedMedicines.isEmpty)
          const _EmptyComparison()
        else
          FutureBuilder<List<_MedicineOfferResult>>(
            future: _offers,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LoadingBlock();
              }
              if (snapshot.hasError) {
                return ErrorBlock(
                  message: context.tr(
                    'تعذر جلب عروض القائمة.',
                    'Could not load list offers.',
                  ),
                  onRetry: _retry,
                );
              }

              final results = snapshot.data ?? const <_MedicineOfferResult>[];
              if (results.isNotEmpty &&
                  results.every((result) => result.failed)) {
                return ErrorBlock(
                  message: context.tr(
                    'تعذر جلب عروض الأدوية. لم تُفسر الأخطاء على أنها عدم توفر.',
                    'Could not load medicine offers. Request failures are not treated as unavailable stock.',
                  ),
                  onRetry: _retry,
                );
              }

              final noOffers =
                  results.isNotEmpty &&
                  results.every(
                    (result) => !result.failed && result.offers.isEmpty,
                  );
              if (noOffers) return const _NoOffers();

              final hasFailures = results.any((result) => result.failed);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (hasFailures) ...[
                    _PartialFailureNotice(onRetry: _retry),
                    const SizedBox(height: 12),
                  ],
                  for (final result in results)
                    _MedicineSection(result: result),
                ],
              );
            },
          ),
      ],
    ),
  );
}

class _ComparisonNotice extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF8E9),
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: const Color(0xFFF2E6C8)),
    ),
    child: Text(
      context.tr(
        'هذه مقارنة استرشادية لعروض كل دواء على حدة. لا يتوفر حاليًا معرّف صيدلية ثابت أو بيانات مخزون ووحدة بيع كافية؛ لذلك لا ندمج الصيدليات ولا نحسب إجماليًا أو نرتب الأرخص للقائمة كاملة.',
        'This is an indicative comparison of offers for each medicine separately. The available data is not sufficient to merge pharmacy offers, calculate a basket total, or rank pharmacies for the whole list.',
      ),
      style: const TextStyle(
        color: Color(0xFF78643D),
        height: 1.5,
        fontSize: 12,
      ),
    ),
  );
}

class _EmptyComparison extends StatelessWidget {
  const _EmptyComparison();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Text(
      context.tr(
        'لا توجد أدوية في القائمة لمقارنتها.',
        'There are no medicines in the list to compare.',
      ),
      textAlign: TextAlign.center,
      style: TextStyle(color: shifaMuted),
    ),
  );
}

class _NoOffers extends StatelessWidget {
  const _NoOffers();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Text(
      context.tr(
        'لم تُرجع الخدمة عروضًا للأدوية المطلوبة.',
        'The service returned no offers for the requested medicines.',
      ),
      textAlign: TextAlign.center,
      style: TextStyle(color: shifaMuted),
    ),
  );
}

class _PartialFailureNotice extends StatelessWidget {
  const _PartialFailureNotice({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF1E8),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr(
            'تعذر جلب عروض دواء واحد أو أكثر. لم تُعتبر هذه الأدوية غير متوفرة، والنتائج المعروضة غير مكتملة.',
            'Could not load offers for one or more medicines. They are not marked unavailable, and the displayed results are incomplete.',
          ),
          style: const TextStyle(
            color: Color(0xFF8A5428),
            height: 1.45,
            fontSize: 12,
          ),
        ),
        TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: Text(context.tr('إعادة المحاولة', 'Retry')),
        ),
      ],
    ),
  );
}

class _MedicineSection extends StatelessWidget {
  const _MedicineSection({required this.result});
  final _MedicineOfferResult result;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE9F0EC)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              result.requested.medicine.name,
              style: const TextStyle(
                color: shifaInk,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              context.tr(
                '${result.requested.medicine.strength} · الكمية المطلوبة: ${result.requested.quantity}',
                '${result.requested.medicine.strength} · Requested quantity: ${result.requested.quantity}',
              ),
              style: const TextStyle(color: shifaMuted, fontSize: 12),
            ),
            const SizedBox(height: 12),
            if (result.failed)
              Text(
                context.tr(
                  'تعذر تحميل عروض هذا الدواء. أعد المحاولة؛ لم يُعتبر غير متوفر.',
                  'Could not load this medicine’s offers. Retry; it is not marked unavailable.',
                ),
                style: TextStyle(color: Color(0xFF8A5428), height: 1.45),
              )
            else if (result.offers.isEmpty)
              Text(
                context.tr(
                  'لا توجد عروض مرجعة لهذا الدواء.',
                  'There are no reference offers for this medicine.',
                ),
                style: TextStyle(color: shifaMuted),
              )
            else
              for (final offer in result.offers) _OfferRow(offer: offer),
          ],
        ),
      ),
    ),
  );
}

class _OfferRow extends StatelessWidget {
  const _OfferRow({required this.offer});

  final _OfferPreview offer;

  String _availabilityLabel(BuildContext context) {
    if (offer.available == false) {
      return context.tr(
        'غير متوفر حسب بيانات العرض',
        'Marked unavailable in this offer',
      );
    }
    if (offer.available != true) {
      return context.tr('حالة التوفر غير معروفة', 'Availability is unknown');
    }
    return context.tr(
      'معلن متوفر حسب بيانات العرض',
      'Marked available in this offer',
    );
  }

  String _stockLabel(BuildContext context) {
    final stock = offer.stockQuantity;
    if (stock == null) {
      return context.tr(
        'كمية المخزون غير متاحة للتأكيد.',
        'Stock quantity is not available for confirmation.',
      );
    }
    return context.tr(
      'المخزون المعلن: $stock. وحدة البيع غير محددة، لذلك لا يمكن تأكيد كفايته للكمية المطلوبة.',
      'Reported stock: $stock. The sale unit is unspecified, so sufficiency for the requested quantity cannot be confirmed.',
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 9),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFF8FBF9),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: const Color(0xFFE7EFEB)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(
              Icons.local_pharmacy_outlined,
              color: shifaGreen,
              size: 19,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                offer.pharmacyName.isEmpty
                    ? context.tr(
                        'اسم الصيدلية غير متاح',
                        'Pharmacy name unavailable',
                      )
                    : offer.pharmacyName,
                style: const TextStyle(
                  color: shifaInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        if (offer.area != null) ...[
          const SizedBox(height: 3),
          Text(
            offer.area!,
            style: const TextStyle(color: shifaMuted, fontSize: 12),
          ),
        ],
        const SizedBox(height: 7),
        Text(
          offer.price == null
              ? context.tr(
                  'السعر غير متاح في بيانات العرض',
                  'Price is not available in this offer',
                )
              : offer.currency == null
              ? context.tr(
                  'السعر المعروض: ${offer.price!.toStringAsFixed(2)} · العملة غير محددة',
                  'Listed price: ${offer.price!.toStringAsFixed(2)} · Currency unspecified',
                )
              : context.tr(
                  'السعر المعروض: ${offer.price!.toStringAsFixed(2)} ${offer.currency}',
                  'Listed price: ${offer.price!.toStringAsFixed(2)} ${offer.currency}',
                ),
          style: const TextStyle(
            color: shifaDeepGreen,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _availabilityLabel(context),
          style: TextStyle(
            color: offer.available == false
                ? const Color(0xFF9B672E)
                : shifaMuted,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _stockLabel(context),
          style: const TextStyle(color: shifaMuted, fontSize: 11, height: 1.4),
        ),
        const SizedBox(height: 4),
        Text(
          offer.pharmacyId == null
              ? context.tr(
                  'هوية الصيدلية غير مؤكدة؛ لم تُدمج هذه النتيجة مع عروض أخرى.',
                  'Pharmacy identity is unconfirmed; this result is not merged with other offers.',
                )
              : context.tr(
                  'معرّف الصيدلية متاح في هذه الاستجابة، لكن لا يوجد عقد معتمد أو بيانات كافية لتأكيد القائمة كاملة.',
                  'A pharmacy ID is present, but the response does not provide enough confirmed data to total the whole list.',
                ),
          style: const TextStyle(color: shifaMuted, fontSize: 11, height: 1.4),
        ),
      ],
    ),
  );
}

class _RequestedMedicine {
  _RequestedMedicine({required this.medicine, required this.quantity});

  final Medicine medicine;
  int quantity;
}

class _MedicineOfferResult {
  const _MedicineOfferResult({
    required this.requested,
    this.offers = const [],
    this.error = false,
  });

  final _RequestedMedicine requested;
  final List<_OfferPreview> offers;
  final bool error;

  bool get failed => error;
}

class _OfferPreview {
  const _OfferPreview({
    required this.pharmacyName,
    required this.pharmacyId,
    required this.area,
    required this.price,
    required this.currency,
    required this.available,
    required this.stockQuantity,
  });

  factory _OfferPreview.fromJson(Map<String, dynamic> json) {
    final rawPrice = json['price'];
    final price = rawPrice is num && rawPrice.isFinite && rawPrice >= 0
        ? rawPrice.toDouble()
        : null;
    final rawAvailability = json['available'];
    final status = json['availabilityStatus'];
    final bool? available = rawAvailability is bool
        ? rawAvailability
        : status == 'available'
        ? true
        : status == 'unavailable'
        ? false
        : null;
    final rawStock = json['stockQuantity'];
    final stockQuantity = rawStock is int && rawStock >= 0 ? rawStock : null;

    return _OfferPreview(
      pharmacyName: (json['pharmacyName'] ?? json['name']) is String
          ? (json['pharmacyName'] ?? json['name']) as String
          : '',
      pharmacyId: _stringValue(json['pharmacyId']),
      area: _stringValue(json['area']),
      price: price,
      currency: _stringValue(json['currency']),
      available: available,
      stockQuantity: stockQuantity,
    );
  }

  final String pharmacyName;
  final String? pharmacyId;
  final String? area;
  final double? price;
  final String? currency;
  final bool? available;
  final int? stockQuantity;

  static String? _stringValue(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    if (value is num) return value.toString();
    return null;
  }
}
