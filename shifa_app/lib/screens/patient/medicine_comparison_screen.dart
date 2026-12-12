import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../theme_tokens.dart';
import '../../models/medicine.dart';
import '../../services/api_client.dart';
import '../../services/cart_store.dart';
import '../../widgets/async_states.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

class MedicineComparisonScreen extends StatefulWidget {
  const MedicineComparisonScreen({super.key, required this.medicine});
  final Medicine medicine;

  @override
  State<MedicineComparisonScreen> createState() =>
      _MedicineComparisonScreenState();
}

class _MedicineComparisonScreenState extends State<MedicineComparisonScreen> {
  late Future<List<_MedicineOfferData>> _offers;

  @override
  void initState() {
    super.initState();
    _offers = _fetchOffers();
  }

  Future<List<_MedicineOfferData>> _fetchOffers() async =>
      (await ApiClient.fetchOfferRows(widget.medicine.id))
          .map(_MedicineOfferData.fromJson)
          .toList();

  void _reload() {
    setState(() {
      _offers = _fetchOffers();
    });
  }

  void _addToCart(_MedicineOfferData offer) {
    if (!offer.canAddToCart) return;
    final added = CartStore.instance.addOrIncrement(
      medicine: widget.medicine,
      offer: offer.toCartOffer(),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added
              ? context.tr(
                  'تمت إضافة ${widget.medicine.name} إلى السلة.',
                  '${widget.medicine.name} was added to the cart.',
                )
              : context.tr(
                  'زادت كمية ${widget.medicine.name} في السلة.',
                  'The quantity of ${widget.medicine.name} in the cart went up.',
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final medicine = widget.medicine;
    return PatientShell(
      title: context.tr('مقارنة الأسعار', 'Price comparison'),
      selectedIndex: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeading(
            title: context.tr('مقارنة العروض', 'Compare offers'),
            subtitle: '${medicine.name} · ${medicine.strength}',
          ),
          SectionCard(
            margin: const EdgeInsets.only(bottom: ShifaSpacing.md),
            padding: const EdgeInsetsDirectional.fromSTEB(
              ShifaSpacing.md,
              ShifaSpacing.sm,
              ShifaSpacing.md,
              ShifaSpacing.sm,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context)
                    .pushNamed(AppRoutes.patientAssistant, arguments: medicine),
                icon: const Icon(Icons.support_agent_rounded, size: 18),
                label: Text(
                  context.tr(
                    'معلومات عن هذا الدواء من نشرته الرسمية',
                    "Information about this medicine from its official label",
                  ),
                ),
              ),
            ),
          ),
          FutureBuilder<List<_MedicineOfferData>>(
            future: _offers,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LoadingBlock();
              }
              if (snapshot.hasError) {
                return ErrorBlock(
                  message: context.tr(
                    'تعذر تحميل عروض الصيدليات. تحقق من اتصالك ثم حاول مرة أخرى.',
                    'Could not load pharmacy offers. Check your connection and retry.',
                  ),
                  onRetry: _reload,
                );
              }
              final offers = snapshot.data!;
              if (offers.isEmpty) {
                return EmptyState(
                  icon: Icons.local_pharmacy_outlined,
                  title: context.tr(
                    'لا توجد عروض لهذا الدواء حاليًا.',
                    'There are no offers for this medicine right now.',
                  ),
                  inCard: true,
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final offer in offers)
                    _OfferCard(offer: offer, onAdd: () => _addToCart(offer)),
                ],
              );
            },
          ),
          SectionCard(
            color: ShifaColors.warningContainer,
            borderColor: ShifaColors.warningContainer,
            margin: EdgeInsets.zero,
            padding: const EdgeInsetsDirectional.fromSTEB(
              ShifaSpacing.md,
              ShifaSpacing.sm,
              ShifaSpacing.md,
              ShifaSpacing.sm,
            ),
            child: Text(
              context.tr(
                'تحقّق من الصيدلية مباشرة قبل اتخاذ قرار صحي، فقد تتغير الأسعار والتوفر.',
                'Check with the pharmacy directly before any health decision; prices and availability may change.',
              ),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: ShifaColors.warning, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.offer, required this.onAdd});
  final _MedicineOfferData offer;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => SectionCard(
    padding: const EdgeInsets.all(ShifaSpacing.md),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < ShifaBreakpoints.compact;
        final pharmacy = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: ShifaColors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.local_pharmacy_outlined,
                color: ShifaColors.primaryDark,
              ),
            ),
            const SizedBox(width: ShifaSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    offer.pharmacyName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: ShifaColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: ShifaSpacing.xxs),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.place_outlined,
                        size: 14,
                        color: ShifaColors.textSecondary,
                      ),
                      const SizedBox(width: ShifaSpacing.xxs),
                      Flexible(
                        child: Text(
                          offer.area,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: ShifaColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
        final status = StatusChip(
          label: offer.available == null
              ? context.tr('التوفر غير معروف', 'Availability unknown')
              : offer.available!
              ? context.tr('متوفر', 'Available')
              : context.tr('غير متوفر', 'Unavailable'),
          color: offer.available == null
              ? ShifaColors.warning
              : offer.available!
              ? ShifaColors.success
              : ShifaColors.error,
        );
        final price = Text(
          offer.price == null
              ? context.tr('السعر غير معروف', 'Price unknown')
              : '${offer.price!.toStringAsFixed(2)} ₪',
          textAlign: TextAlign.end,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: ShifaColors.primaryDark,
            fontWeight: FontWeight.w800,
          ),
        );
        final addButton = FilledButton.tonalIcon(
          onPressed: offer.canAddToCart ? onAdd : null,
          icon: const Icon(Icons.add_shopping_cart_rounded),
          label: Text(
            offer.available == null
                ? context.tr('التوفر غير معروف', 'Availability unknown')
                : offer.available!
                ? context.tr('أضف للسلة', 'Add to cart')
                : context.tr('غير متوفر', 'Unavailable'),
          ),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(ShifaSizes.touchTarget),
          ),
        );
        return compact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  pharmacy,
                  const SizedBox(height: ShifaSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      status,
                      const SizedBox(width: ShifaSpacing.xs),
                      Flexible(child: price),
                    ],
                  ),
                  const SizedBox(height: ShifaSpacing.sm),
                  addButton,
                ],
              )
            : Row(
                children: [
                  Expanded(child: pharmacy),
                  const SizedBox(width: ShifaSpacing.md),
                  status,
                  const SizedBox(width: ShifaSpacing.md),
                  SizedBox(
                    width: 190,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        price,
                        const SizedBox(height: ShifaSpacing.xs),
                        addButton,
                      ],
                    ),
                  ),
                ],
              );
      },
    ),
  );
}

class _MedicineOfferData {
  const _MedicineOfferData({
    required this.pharmacyId,
    required this.pharmacyName,
    required this.area,
    required this.price,
    required this.available,
  });

  factory _MedicineOfferData.fromJson(Map<String, dynamic> json) =>
      _MedicineOfferData(
        pharmacyId: ((json['pharmacyId'] ?? json['id']) as num?)?.toInt(),
        pharmacyName: (json['pharmacyName'] ?? json['name']) as String,
        area: json['area'] as String,
        price: json['price'] is num ? (json['price'] as num).toDouble() : null,
        available: json['available'] is bool ? json['available'] as bool : null,
      );

  final int? pharmacyId;
  final String pharmacyName;
  final String area;
  final double? price;
  final bool? available;

  bool get canAddToCart => available == true && price != null;

  PharmacyOffer toCartOffer() => PharmacyOffer(
    pharmacyId: pharmacyId,
    pharmacyName: pharmacyName,
    area: area,
    price: price!,
    available: true,
  );
}
