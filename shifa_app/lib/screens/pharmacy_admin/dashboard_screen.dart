import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../data/sample_catalog.dart';
import '../../theme_tokens.dart';
import '../../models/medicine.dart';
import '../../widgets/sample_badge.dart';

class PharmacistDashboardScreen extends StatefulWidget {
  const PharmacistDashboardScreen({super.key});

  @override
  State<PharmacistDashboardScreen> createState() =>
      _PharmacistDashboardScreenState();
}

class _PharmacistDashboardScreenState extends State<PharmacistDashboardScreen> {
  late final List<_ListingDraft> _listings;

  @override
  void initState() {
    super.initState();
    _listings = [
      for (final medicine in sampleMedicines)
        _ListingDraft(
          medicine: medicine,
          price: (sampleOffers[medicine.id]?.first.price ?? 0).toStringAsFixed(
            2,
          ),
          available: sampleOffers[medicine.id]?.first.available ?? false,
        ),
    ];
  }

  @override
  void dispose() {
    for (final listing in _listings) {
      listing.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('مدير الصيدلية | Pharmacy Manager'),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      actions: [
        IconButton(
          tooltip: 'تبديل المعاينة',
          onPressed: () => Navigator.of(context).pushNamed(AppRoutes.login),
          icon: const Icon(Icons.switch_account_outlined),
        ),
      ],
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, color: Color(0xFFE8EFEB)),
      ),
    ),
    body: Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1050),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 550;
                  final title = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'لوحة مدير الصيدلية (Pharmacy Manager Dashboard)',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              color: shifaInk,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'إدارة قوائم الأدوية والأسعار والتوفر',
                        style: TextStyle(color: shifaMuted),
                      ),
                    ],
                  );
                  final badge = const SampleBadge();
                  return compact
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [title, const SizedBox(height: 12), badge],
                        )
                      : Row(
                          children: [
                            Expanded(child: title),
                            badge,
                          ],
                        );
                },
              ),
              const SizedBox(height: 17),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E9),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Text(
                  'هذه لوحة توضيحية فقط. التعديلات تبقى مؤقتة في هذه الصفحة ولا تُحفظ أو تُرسل إلى خادم.',
                  style: TextStyle(
                    color: Color(0xFF78643D),
                    height: 1.5,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('إضافة القوائم ستتوفر لاحقاً.')),
                ),
                icon: const Icon(Icons.add_rounded),
                label: const Text('إضافة دواء للقائمة'),
                style: FilledButton.styleFrom(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 15,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              for (final listing in _listings)
                _ListingCard(
                  listing: listing,
                  onChanged: () => setState(() {}),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ListingDraft {
  _ListingDraft({
    required this.medicine,
    required String price,
    required this.available,
  }) : price = TextEditingController(text: price);
  final Medicine medicine;
  final TextEditingController price;
  bool available;
  void dispose() => price.dispose();
}

class _ListingCard extends StatelessWidget {
  const _ListingCard({required this.listing, required this.onChanged});
  final _ListingDraft listing;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 13),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xFFE9F0EC)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            listing.medicine.name,
            style: const TextStyle(
              color: shifaInk,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${listing.medicine.genericName} · ${listing.medicine.strength}',
            style: const TextStyle(color: shifaMuted, fontSize: 13),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 490;
              final price = SizedBox(
                width: narrow ? double.infinity : 190,
                child: TextField(
                  controller: listing.price,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'السعر التجريبي (₪)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              );
              final availability = SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('متوفر', style: TextStyle(color: shifaInk)),
                subtitle: const Text(
                  'حالة تجريبية',
                  style: TextStyle(color: shifaMuted, fontSize: 12),
                ),
                value: listing.available,
                activeThumbColor: shifaGreen,
                onChanged: (value) {
                  listing.available = value;
                  onChanged();
                },
              );
              return narrow
                  ? Column(children: [price, availability])
                  : Row(
                      children: [
                        price,
                        const SizedBox(width: 20),
                        Expanded(child: availability),
                      ],
                    );
            },
          ),
        ],
      ),
    ),
  );
}
