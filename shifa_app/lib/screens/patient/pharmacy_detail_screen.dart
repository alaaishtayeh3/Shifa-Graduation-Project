import 'package:flutter/material.dart';

import '../../widgets/product_card.dart';
import '../../services/platform_api.dart';
import '../../models/platform_models.dart';
import '../../models/pharmacy_catalog.dart';
import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/json_helpers.dart';
import '../../models/pharmacy_profile.dart';
import '../../services/cart_store.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

enum _Tab { medicines, about, hours, reviews, products }

/// A pharmacy's own page, like a small shop of its own: its medicines and prices (order from
/// this pharmacy only), plus its contact details, opening hours, delivery zones and reviews.
class PharmacyDetailScreen extends StatefulWidget {
  const PharmacyDetailScreen({super.key, required this.pharmacyId});

  final int pharmacyId;

  @override
  State<PharmacyDetailScreen> createState() => _PharmacyDetailScreenState();
}

class _PharmacyDetailScreenState extends State<PharmacyDetailScreen> {
  _Tab _tab = _Tab.medicines;

  String _label(BuildContext context, _Tab tab) => switch (tab) {
    _Tab.medicines => context.tr('الأدوية', 'Medicines'),
    _Tab.about => context.tr('عن الصيدلية', 'About'),
    _Tab.hours => context.tr('الدوام والتوصيل', 'Hours & delivery'),
    _Tab.reviews => context.tr('التقييمات', 'Reviews'),
    _Tab.products => context.tr('المنتجات والخدمات', 'Products & services'),
  };

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('الصيدلية', 'Pharmacy'),
    selectedIndex: 2,
    child: AsyncSection<PharmacyProfile>(
      load: () => PharmaciesApi.profile(widget.pharmacyId),
      builder: (context, pharmacy, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Banner(pharmacy: pharmacy),
          Wrap(
            spacing: ShifaSpacing.xs,
            runSpacing: ShifaSpacing.xs,
            children: [
              for (final tab in _Tab.values)
                ChoiceChip(
                  label: Text(_label(context, tab)),
                  selected: _tab == tab,
                  selectedColor: ShifaColors.selectedSurface,
                  showCheckmark: false,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (_) => setState(() => _tab = tab),
                ),
            ],
          ),
          const SizedBox(height: ShifaSpacing.md),
          switch (_tab) {
            _Tab.medicines => _Shelf(pharmacy: pharmacy),
            _Tab.about => _Contact(pharmacy: pharmacy),
            _Tab.hours => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Hours(pharmacy: pharmacy),
                _Zones(pharmacy: pharmacy),
              ],
            ),
            _Tab.reviews => _Reviews(pharmacyId: pharmacy.id),
            _Tab.products => _ProductsAndServices(pharmacy: pharmacy),
          },
        ],
      ),
    ),
  );
}

/// The extra services and the health and beauty products this pharmacy published.
class _ProductsAndServices extends StatelessWidget {
  const _ProductsAndServices({required this.pharmacy});

  final PharmacyProfile pharmacy;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (pharmacy.services.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: ShifaSpacing.md),
          child: Wrap(
            spacing: ShifaSpacing.xs,
            runSpacing: ShifaSpacing.xs,
            children: [
              for (final key in pharmacy.services)
                if (pharmacyServices[key] case final name?)
                  Chip(
                    avatar: const Icon(Icons.check_rounded, size: 17),
                    label: Text(context.tr(name.$1, name.$2)),
                  ),
            ],
          ),
        ),
      AsyncSection<List<Product>>(
        load: () => PlatformApi.products(pharmacyId: pharmacy.id),
        builder: (context, products, _) => products.isEmpty
            ? EmptyState(
                icon: Icons.spa_outlined,
                title: context.tr(
                  'لم تنشر هذه الصيدلية منتجات بعد.',
                  'This pharmacy has not published products yet.',
                ),
              )
            : Column(
                children: [
                  for (final product in products) ProductCard(product),
                ],
              ),
      ),
    ],
  );
}

/// The top of the pharmacy's page: its name, where it is, and whether it is open.
class _Banner extends StatelessWidget {
  const _Banner({required this.pharmacy});

  final PharmacyProfile pharmacy;

  Widget _pill(String text, {IconData? icon}) => Container(
    padding: const EdgeInsetsDirectional.fromSTEB(
      ShifaSpacing.sm,
      ShifaSpacing.xs,
      ShifaSpacing.sm,
      ShifaSpacing.xs,
    ),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(ShifaRadii.pill),
      border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 15, color: Colors.white),
          const SizedBox(width: 6),
        ],
        Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < ShifaBreakpoints.compact;
      return Container(
        margin: const EdgeInsets.only(bottom: ShifaSpacing.md),
        padding: EdgeInsets.all(compact ? ShifaSpacing.md : ShifaSpacing.xl),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              ShifaColors.brandDeep,
              ShifaColors.primary,
              ShifaColors.brandAccent,
            ],
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
          ),
          borderRadius: BorderRadius.circular(ShifaRadii.panel),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: ShifaSizes.touchTarget,
                  height: ShifaSizes.touchTarget,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(ShifaRadii.control),
                  ),
                  child: Icon(
                    Icons.local_pharmacy_rounded,
                    color: ShifaColors.primaryDark,
                    size: 27,
                  ),
                ),
                const SizedBox(width: ShifaSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pharmacy.name,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: ShifaSpacing.xxs),
                      Text(
                        pharmacy.address == null
                            ? pharmacy.area
                            : '${pharmacy.area} · ${pharmacy.address}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: ShifaSpacing.md),
            Wrap(
              spacing: ShifaSpacing.xs,
              runSpacing: ShifaSpacing.xs,
              children: [
                if (pharmacy.openNow != null)
                  _pill(
                    pharmacy.openNow!
                        ? context.tr('مفتوحة الآن', 'Open now')
                        : context.tr('مغلقة الآن', 'Closed now'),
                    icon: pharmacy.openNow!
                        ? Icons.check_circle_outline_rounded
                        : Icons.schedule_rounded,
                  ),
                if (pharmacy.ratingCount > 0)
                  _pill(
                    '${pharmacy.averageRating?.toStringAsFixed(1)} (${pharmacy.ratingCount})',
                    icon: Icons.star_rounded,
                  ),
                _pill(
                  pharmacy.deliveryAvailable
                      ? context.tr('توصيل متاح', 'Delivery available')
                      : context.tr('استلام من الصيدلية', 'Pickup only'),
                  icon: pharmacy.deliveryAvailable
                      ? Icons.delivery_dining_outlined
                      : Icons.storefront_outlined,
                ),
                if (pharmacy.phone != null)
                  _pill(pharmacy.phone!, icon: Icons.phone_outlined),
              ],
            ),
          ],
        ),
      );
    },
  );
}

/// This pharmacy's shelf: search, its medicines with its own prices, and a basket summary.
class _Shelf extends StatefulWidget {
  const _Shelf({required this.pharmacy});

  final PharmacyProfile pharmacy;

  @override
  State<_Shelf> createState() => _ShelfState();
}

class _ShelfState extends State<_Shelf> {
  String _query = '';

  bool _matches(PharmacyMedicine item) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return item.medicine.name.toLowerCase().contains(q) ||
        item.medicine.genericName.toLowerCase().contains(q);
  }

  void _add(PharmacyMedicine item) {
    final added = CartStore.instance.addOrIncrement(
      medicine: item.medicine,
      offer: item.offerFrom(widget.pharmacy),
    );
    showMessage(
      context,
      added
          ? context.tr(
              'تمت إضافة ${item.medicine.name} إلى السلة.',
              '${item.medicine.name} was added to the cart.',
            )
          : context.tr(
              'زادت كمية ${item.medicine.name} في السلة.',
              'The quantity of ${item.medicine.name} in the cart went up.',
            ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _BasketBar(pharmacy: widget.pharmacy),
      TextField(
        onChanged: (value) => setState(() => _query = value),
        decoration: InputDecoration(
          hintText: context.tr(
            'ابحث في أدوية هذه الصيدلية',
            "Search this pharmacy's medicines",
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: ShifaColors.primary,
          ),
          filled: true,
          fillColor: ShifaColors.surface,
          contentPadding: const EdgeInsetsDirectional.fromSTEB(
            ShifaSpacing.md,
            ShifaSpacing.md,
            ShifaSpacing.md,
            ShifaSpacing.md,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(ShifaRadii.control),
            borderSide: BorderSide(color: ShifaColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(ShifaRadii.control),
            borderSide: BorderSide(color: ShifaColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(ShifaRadii.control),
            borderSide: const BorderSide(
              color: ShifaColors.primary,
              width: 1.5,
            ),
          ),
        ),
      ),
      const SizedBox(height: ShifaSpacing.md),
      AsyncSection<List<PharmacyMedicine>>(
        load: () => PharmaciesApi.medicines(widget.pharmacy.id),
        builder: (context, items, _) {
          if (items.isEmpty) {
            return _Empty(
              context.tr(
                'لم تضف هذه الصيدلية أي أدوية بعد.',
                'This pharmacy has not listed any medicines yet.',
              ),
            );
          }
          final shown = items.where(_matches).toList();
          if (shown.isEmpty) {
            return _Empty(
              context.tr(
                'لا توجد أدوية مطابقة لبحثك.',
                'No medicines match your search.',
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final item in shown)
                _MedicineRow(item: item, onAdd: () => _add(item)),
            ],
          );
        },
      ),
    ],
  );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      EmptyState(icon: Icons.medication_outlined, title: text);
}

/// Shows what is in the basket from this pharmacy, with a way to open the cart.
class _BasketBar extends StatelessWidget {
  const _BasketBar({required this.pharmacy});

  final PharmacyProfile pharmacy;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: CartStore.instance,
    builder: (context, _) {
      final lines = CartStore.instance.items.where(
        (item) => item.belongsToPharmacy(
          pharmacyId: pharmacy.id,
          pharmacyName: pharmacy.name,
          pharmacyArea: pharmacy.area,
        ),
      );
      final units = lines.fold<int>(0, (sum, item) => sum + item.quantity);
      if (units == 0) return const SizedBox.shrink();
      final total = CartStore.instance.subtotalForPharmacy(
        pharmacyId: pharmacy.id,
        pharmacyName: pharmacy.name,
        pharmacyArea: pharmacy.area,
      );
      return SectionCard(
        color: ShifaColors.selectedSurface,
        borderColor: ShifaColors.border,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < ShifaBreakpoints.compact;
            final summary = Row(
              children: [
                Icon(
                  Icons.shopping_basket_outlined,
                  color: ShifaColors.primaryDark,
                ),
                const SizedBox(width: ShifaSpacing.xs),
                Expanded(
                  child: Text(
                    context.tr(
                      '$units من هذه الصيدلية · ${shekel(total)}',
                      '$units from this pharmacy · ${shekel(total)}',
                    ),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: ShifaColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            );
            final viewCart = FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.square(ShifaSizes.touchTarget),
              ),
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.patientCart),
              child: Text(context.tr('عرض السلة', 'View cart')),
            );
            return compact
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      summary,
                      const SizedBox(height: ShifaSpacing.sm),
                      viewCart,
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: summary),
                      const SizedBox(width: ShifaSpacing.md),
                      viewCart,
                    ],
                  );
          },
        ),
      );
    },
  );
}

class _MedicineRow extends StatelessWidget {
  const _MedicineRow({required this.item, required this.onAdd});

  final PharmacyMedicine item;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final medicine = item.medicine;
    return SectionCard(
      margin: const EdgeInsets.only(bottom: ShifaSpacing.sm),
      padding: const EdgeInsets.all(ShifaSpacing.md),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < ShifaBreakpoints.compact;
          final medicineInfo = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: ShifaSizes.touchTarget,
                height: ShifaSizes.touchTarget,
                decoration: BoxDecoration(
                  color: ShifaColors.primaryContainer,
                  borderRadius: BorderRadius.circular(ShifaRadii.control),
                ),
                child: Icon(
                  Icons.medication_outlined,
                  color: ShifaColors.primaryDark,
                ),
              ),
              const SizedBox(width: ShifaSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      medicine.name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: ShifaColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: ShifaSpacing.xxs),
                    Text(
                      '${medicine.genericName} · ${medicine.strength}',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: ShifaColors.textSecondary),
                    ),
                    if (medicine.requiresPrescription) ...[
                      const SizedBox(height: ShifaSpacing.xs),
                      StatusChip(
                        label: context.tr(
                          'يحتاج وصفة طبية',
                          'Prescription required',
                        ),
                        color: ShifaColors.warning,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
          final priceAndAction = Row(
            children: [
              Expanded(
                child: Text(
                  shekel(item.price),
                  textAlign: TextAlign.end,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: item.available
                        ? ShifaColors.primaryDark
                        : ShifaColors.textSecondary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: ShifaSpacing.sm),
              if (item.available)
                FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.square(ShifaSizes.touchTarget),
                  ),
                  onPressed: onAdd,
                  child: Text(context.tr('أضف للسلة', 'Add to cart')),
                )
              else
                StatusChip(
                  label: context.tr('غير متوفر', 'Unavailable'),
                  color: ShifaColors.error,
                ),
            ],
          );
          return compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    medicineInfo,
                    const SizedBox(height: ShifaSpacing.md),
                    priceAndAction,
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: medicineInfo),
                    const SizedBox(width: ShifaSpacing.md),
                    SizedBox(width: 220, child: priceAndAction),
                  ],
                );
        },
      ),
    );
  }
}

String dayName(BuildContext context, int day) {
  const ar = [
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
  ];
  const en = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];
  return context.tr(ar[day % 7], en[day % 7]);
}

class _Heading extends StatelessWidget {
  const _Heading(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(bottom: ShifaSpacing.sm),
    child: Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: ShifaColors.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: ShifaColors.primaryDark, size: 19),
        ),
        const SizedBox(width: ShifaSpacing.sm),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: ShifaColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Contact extends StatelessWidget {
  const _Contact({required this.pharmacy});

  final PharmacyProfile pharmacy;

  Widget _line(BuildContext context, IconData icon, String text) => Padding(
    padding: const EdgeInsetsDirectional.only(bottom: ShifaSpacing.xs),
    child: Row(
      children: [
        Icon(icon, size: 18, color: ShifaColors.textSecondary),
        const SizedBox(width: ShifaSpacing.xs),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: ShifaColors.textPrimary),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(
          Icons.info_outline_rounded,
          context.tr('معلومات الصيدلية', 'About the pharmacy'),
        ),
        _line(
          context,
          Icons.location_on_outlined,
          pharmacy.address ??
              context.tr('العنوان غير متوفر', 'Address not available'),
        ),
        _line(
          context,
          Icons.phone_outlined,
          pharmacy.phone ??
              context.tr('رقم الهاتف غير متوفر', 'Phone not available'),
        ),
        _line(
          context,
          Icons.delivery_dining_outlined,
          pharmacy.deliveryAvailable
              ? context.tr('تقدّم خدمة التوصيل', 'Offers delivery')
              : context.tr('لا تقدّم خدمة التوصيل', 'Does not offer delivery'),
        ),
        if (pharmacy.ratingCount > 0)
          Row(
            children: [
              StarRating(stars: pharmacy.averageRating ?? 0),
              const SizedBox(width: ShifaSpacing.xs),
              Text(
                '${pharmacy.averageRating?.toStringAsFixed(1)} (${pharmacy.ratingCount})',
                style: TextStyle(color: shifaMuted),
              ),
            ],
          ),
      ],
    ),
  );
}

class _Hours extends StatelessWidget {
  const _Hours({required this.pharmacy});

  final PharmacyProfile pharmacy;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(
          Icons.schedule_rounded,
          context.tr('ساعات العمل', 'Opening hours'),
        ),
        if (pharmacy.hours.isEmpty)
          Text(
            context.tr(
              'لم تنشر الصيدلية ساعات عملها بعد.',
              'The pharmacy has not published its opening hours yet.',
            ),
            style: TextStyle(color: shifaMuted),
          )
        else
          for (final hours in pharmacy.hours)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                bottom: ShifaSpacing.xxs,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      dayName(context, hours.day),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: ShifaColors.textSecondary),
                    ),
                  ),
                  Text(
                    hours.closed
                        ? context.tr('مغلقة', 'Closed')
                        : '${hours.opens} - ${hours.closes}',
                    style: TextStyle(
                      color: hours.closed ? ShifaColors.error : shifaInk,
                      fontWeight: FontWeight.w600,
                    ),
                    textDirection: TextDirection.ltr,
                  ),
                ],
              ),
            ),
      ],
    ),
  );
}

class _Zones extends StatelessWidget {
  const _Zones({required this.pharmacy});

  final PharmacyProfile pharmacy;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(
          Icons.map_outlined,
          context.tr('مناطق التوصيل', 'Delivery areas'),
        ),
        if (!pharmacy.deliveryAvailable || pharmacy.deliveryZones.isEmpty)
          Text(
            context.tr(
              'لا يوجد توصيل من هذه الصيدلية حاليًا.',
              'This pharmacy does not deliver at the moment.',
            ),
            style: TextStyle(color: shifaMuted),
          )
        else
          for (final DeliveryZone zone in pharmacy.deliveryZones)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(child: Text(zone.area)),
                  Text(
                    context.tr(
                      'رسوم التوصيل ${shekel(zone.fee)}',
                      'Fee ${shekel(zone.fee)}',
                    ),
                    style: TextStyle(
                      color: shifaDeepGreen,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
      ],
    ),
  );
}

class _Reviews extends StatelessWidget {
  const _Reviews({required this.pharmacyId});

  final int pharmacyId;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(Icons.reviews_outlined, context.tr('التقييمات', 'Reviews')),
        AsyncSection<PharmacyReviews>(
          load: () => PharmaciesApi.reviews(pharmacyId),
          builder: (context, data, _) {
            if (data.count == 0) {
              return Text(
                context.tr(
                  'لا توجد تقييمات بعد. تظهر التقييمات بعد اكتمال الطلبات.',
                  'No reviews yet. Reviews appear after orders are completed.',
                ),
                style: TextStyle(color: shifaMuted, height: 1.5),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      data.average?.toStringAsFixed(1) ?? '',
                      style: TextStyle(
                        color: shifaInk,
                        fontWeight: FontWeight.w800,
                        fontSize: 30,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StarRating(stars: data.average ?? 0),
                        Text(
                          context.tr(
                            '${data.count} تقييم',
                            '${data.count} review(s)',
                          ),
                          style: TextStyle(color: shifaMuted, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (var stars = 5; stars >= 1; stars--)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        SizedBox(width: 22, child: Text('$stars')),
                        const Icon(
                          Icons.star_rounded,
                          size: 14,
                          color: ShifaColors.rating,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: data.count == 0
                                  ? 0
                                  : (data.breakdown[stars] ?? 0) / data.count,
                              minHeight: 7,
                              color: ShifaColors.rating,
                              backgroundColor: ShifaColors.borderSubtle,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 32,
                          child: Text(
                            '${data.breakdown[stars] ?? 0}',
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 26),
                for (final review in data.reviews)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            StarRating(
                              stars: review.stars.toDouble(),
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              review.reviewer,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              formatDate(review.createdAt),
                              style: TextStyle(color: shifaMuted, fontSize: 12),
                            ),
                          ],
                        ),
                        if (review.comment != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              review.comment!,
                              style: const TextStyle(height: 1.5),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}
