import 'package:flutter/material.dart';

import '../../theme_tokens.dart';
import '../../models/medicine.dart';
import '../../services/api_client.dart';
import '../../services/cart_store.dart';
import '../../widgets/async_states.dart';
import '../../widgets/navigation/patient_shell.dart';

class MedicineComparisonScreen extends StatefulWidget {
  const MedicineComparisonScreen({super.key, required this.medicine});
  final Medicine medicine;

  @override
  State<MedicineComparisonScreen> createState() =>
      _MedicineComparisonScreenState();
}

class _MedicineComparisonScreenState extends State<MedicineComparisonScreen> {
  late Future<List<PharmacyOffer>> _offers;

  @override
  void initState() {
    super.initState();
    _offers = ApiClient.fetchOffers(widget.medicine.id);
  }

  void _reload() {
    setState(() => _offers = ApiClient.fetchOffers(widget.medicine.id));
  }

  void _addToCart(PharmacyOffer offer) {
    final added = CartStore.instance.addOrIncrement(
      medicine: widget.medicine,
      offer: offer,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added
              ? 'تمت إضافة ${widget.medicine.name} إلى السلة.'
              : 'زادت كمية ${widget.medicine.name} في السلة.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final medicine = widget.medicine;
    return PatientShell(
      title: 'مقارنة الأسعار',
      selectedIndex: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'مقارنة العروض',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            '${medicine.name} · ${medicine.strength}',
            style: const TextStyle(color: shifaMuted),
          ),
          const SizedBox(height: 18),
          FutureBuilder<List<PharmacyOffer>>(
            future: _offers,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LoadingBlock();
              }
              if (snapshot.hasError) {
                return ErrorBlock(
                  message: snapshot.error.toString(),
                  onRetry: _reload,
                );
              }
              final offers = snapshot.data!;
              if (offers.isEmpty) {
                return const Text('لا توجد عروض لهذا الدواء حاليًا.');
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
          const SizedBox(height: 8),
          const Text(
            'تحقّق من الصيدلية مباشرة قبل اتخاذ قرار صحي، فقد تتغير الأسعار والتوفر.',
            style: TextStyle(color: shifaMuted, height: 1.6, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.offer, required this.onAdd});
  final PharmacyOffer offer;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 12),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(17),
      side: const BorderSide(color: Color(0xFFE9F0EC)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(17),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 500;
          final pharmacy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                offer.pharmacyName,
                style: const TextStyle(
                  color: shifaInk,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'المنطقة: ${offer.area}',
                style: const TextStyle(color: shifaMuted),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    offer.available
                        ? Icons.check_circle_outline
                        : Icons.remove_circle_outline,
                    size: 17,
                    color: offer.available
                        ? shifaGreen
                        : const Color(0xFFB77936),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    offer.available ? 'متوفر' : 'غير متوفر',
                    style: TextStyle(
                      color: offer.available
                          ? shifaDeepGreen
                          : const Color(0xFF9B672E),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ],
          );
          final price = Text(
            '${offer.price.toStringAsFixed(2)} ₪',
            style: const TextStyle(
              color: shifaDeepGreen,
              fontWeight: FontWeight.w800,
              fontSize: 21,
            ),
          );
          final addButton = FilledButton.tonalIcon(
            onPressed: offer.available ? onAdd : null,
            icon: const Icon(Icons.add_shopping_cart_rounded),
            label: Text(offer.available ? 'أضف للسلة' : 'غير متوفر'),
          );
          return compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    pharmacy,
                    const SizedBox(height: 12),
                    price,
                    const SizedBox(height: 9),
                    addButton,
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: pharmacy),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [price, const SizedBox(height: 8), addButton],
                    ),
                  ],
                );
        },
      ),
    ),
  );
}
