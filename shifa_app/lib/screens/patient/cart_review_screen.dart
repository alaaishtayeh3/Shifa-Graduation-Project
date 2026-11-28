import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/cart_item.dart';
import '../../models/json_helpers.dart';
import '../../models/pharmacy_profile.dart';
import '../../models/user_address.dart';
import '../../services/auth_session.dart';
import '../../services/cart_store.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// Read-only draft review of all pharmacy groups in the patient's cart.
/// This screen deliberately has no order submission action.
class CartReviewScreen extends StatefulWidget {
  const CartReviewScreen({super.key, this.cart, this.previewOnly = false});

  final CartStore? cart;
  final bool previewOnly;

  @override
  State<CartReviewScreen> createState() => _CartReviewScreenState();
}

class _CartReviewScreenState extends State<CartReviewScreen> {
  late final AuthSession _auth;
  List<UserAddress> _addresses = const [];
  final Map<int, PharmacyProfile> _pharmacies = {};
  final Set<int> _pharmacyLoadFailures = {};
  int? _selectedAddressId;
  String? _addressError;
  String? _addressOwnerId;
  bool _addressesLoading = false;
  bool _pharmaciesLoading = false;
  String _fulfillment = 'pickup';

  CartStore get _cart => widget.cart ?? CartStore.instance;

  @override
  void initState() {
    super.initState();
    _auth = AuthSession.instance;
    if (!widget.previewOnly) {
      _auth.addListener(_onAuthChanged);
      _onAuthChanged();
      _loadPharmacyProfiles();
    }
  }

  @override
  void dispose() {
    if (!widget.previewOnly) _auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    final user = _auth.user;
    if (user?.role != 'patient') {
      if (_addressOwnerId != null || _addresses.isNotEmpty) {
        setState(() {
          _addressOwnerId = null;
          _addresses = const [];
          _selectedAddressId = null;
          _addressError = null;
          _addressesLoading = false;
        });
      }
      return;
    }
    if (_addressOwnerId == user!.id) return;
    _addressOwnerId = user.id;
    _loadAddresses();
  }

  Future<void> _loadAddresses() async {
    setState(() {
      _addressesLoading = true;
      _addressError = null;
    });
    try {
      final addresses = await AddressesApi.list();
      if (!mounted || _auth.user?.id != _addressOwnerId) return;
      setState(() {
        _addresses = addresses;
        _selectedAddressId =
            addresses.where((address) => address.isDefault).firstOrNull?.id ??
            addresses.firstOrNull?.id;
        _addressesLoading = false;
      });
    } catch (error) {
      if (!mounted || _auth.user?.id != _addressOwnerId) return;
      setState(() {
        _addressError = error.toString();
        _addressesLoading = false;
      });
    }
  }

  Future<void> _loadPharmacyProfiles() async {
    final ids = _cart.items
        .map((item) => item.pharmacyId)
        .whereType<int>()
        .toSet();
    if (ids.isEmpty) return;
    setState(() => _pharmaciesLoading = true);
    final results = await Future.wait(
      ids.map((id) async {
        try {
          return (id: id, profile: await PharmaciesApi.profile(id));
        } catch (_) {
          return (id: id, profile: null);
        }
      }),
    );
    if (!mounted) return;
    setState(() {
      for (final result in results) {
        final profile = result.profile;
        if (profile == null) {
          _pharmacyLoadFailures.add(result.id);
        } else {
          _pharmacies[result.id] = profile;
          _pharmacyLoadFailures.remove(result.id);
        }
      }
      _pharmaciesLoading = false;
    });
  }

  UserAddress? get _selectedAddress {
    for (final address in _addresses) {
      if (address.id == _selectedAddressId) return address;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return PatientShell(
      title: context.tr('مراجعة السلة', 'Cart review'),
      selectedIndex: 7,
      child: widget.previewOnly
          ? AnimatedBuilder(
              animation: _cart,
              builder: (context, _) => _buildReview(context),
            )
          : AuthGate(
              roles: const {'patient'},
              builder: (context) => AnimatedBuilder(
                animation: _cart,
                builder: (context, _) => _buildReview(context),
              ),
            ),
    );
  }

  Widget _buildReview(BuildContext context) {
    final items = _cart.items;
    final groups = _groupByPharmacy(items);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('مراجعة السلة كاملة', 'Review entire cart'),
          subtitle: context.tr(
            'مسودة مراجعة فقط؛ لم يتم إرسال طلب أو حجز توصيل.',
            'Draft review only. No order or delivery has been submitted or booked.',
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const ValueKey('return-to-cart'),
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded),
            label: Text(context.tr('العودة إلى السلة', 'Return to cart')),
          ),
        ),
        if (items.isEmpty)
          EmptyState(
            icon: Icons.shopping_basket_outlined,
            title: context.tr('السلة فارغة حاليًا', 'Your cart is empty'),
            message: context.tr(
              'أضف أدوية من الصيدليات لمراجعتها هنا.',
              'Add medicines from pharmacies to review them here.',
            ),
            actionLabel: context.tr('عرض السلة', 'View cart'),
            onAction: () => Navigator.of(context).maybePop(),
          )
        else ...[
          SectionCard(
            color: ShifaColors.primaryContainer,
            child: Row(
              children: [
                const Icon(Icons.local_pharmacy_outlined),
                const SizedBox(width: ShifaSpacing.sm),
                Expanded(
                  child: Text(
                    context.tr(
                      'عدد الصيدليات المشاركة: ${groups.length}',
                      'Participating pharmacies: ${groups.length}',
                    ),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: ShifaColors.primaryDark,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (final entry in groups.entries)
            _PharmacyReviewCard(
              items: entry.value,
              subtotal: _cart.subtotalForPharmacy(
                pharmacyId: entry.key.pharmacyId,
                pharmacyName: entry.value.first.pharmacyName,
                pharmacyArea: entry.value.first.pharmacyArea,
              ),
            ),
          SectionCard(
            key: const ValueKey('draft-overall-summary'),
            color: ShifaColors.selectedSurface,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr(
                      'الإجمالي الفرعي للأدوية',
                      'Overall medicine subtotal',
                    ),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: ShifaColors.primaryDark,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  shekel(_cart.total),
                  key: const ValueKey('draft-overall-total'),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: ShifaColors.primaryDark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          _buildFulfillment(context, groups),
          const SizedBox(height: ShifaSpacing.sm),
          SectionCard(
            key: const ValueKey('draft-only-notice'),
            color: ShifaColors.warningContainer,
            borderColor: ShifaColors.warningContainer,
            child: Text(
              context.tr(
                'هذه شاشة مراجعة تجريبية. لا يتم إنشاء طلب رئيسي أو طلبات فرعية، ولا يتم تعيين مندوب أو حجز توصيل.',
                'This is a review prototype. It creates no main order or suborders, assigns no courier, and books no delivery.',
              ),
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: ShifaColors.textPrimary, height: 1.5),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFulfillment(
    BuildContext context,
    Map<CartPharmacyIdentity, List<CartItem>> groups,
  ) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr(
            'طريقة الاستلام للسلة كاملة',
            'Fulfillment for the entire cart',
          ),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: ShifaColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) => SegmentedButton<String>(
            key: const ValueKey('draft-fulfillment'),
            segments: [
              ButtonSegment(
                value: 'pickup',
                icon: const Icon(Icons.storefront_outlined),
                label: Text(
                  constraints.maxWidth < 520
                      ? context.tr('استلام', 'Pickup')
                      : context.tr(
                          'استلام من الصيدليات',
                          'Pickup from pharmacies',
                        ),
                ),
              ),
              ButtonSegment(
                value: 'delivery',
                icon: const Icon(Icons.delivery_dining_outlined),
                label: Text(
                  constraints.maxWidth < 520
                      ? context.tr('توصيل', 'Delivery')
                      : context.tr('توصيل موحد', 'One delivery'),
                ),
              ),
            ],
            selected: {_fulfillment},
            showSelectedIcon: false,
            onSelectionChanged: (selection) =>
                setState(() => _fulfillment = selection.first),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: ShifaSpacing.xs),
          child: Text(
            _fulfillment == 'pickup'
                ? context.tr(
                    'ستحتاج إلى استلام كل مجموعة من الصيدلية التابعة لها.',
                    'You would collect each pharmacy group from its pharmacy.',
                  )
                : context.tr(
                    'التوصيل الموحد تصور للمستقبل، ولا يوجد حجز أو مندوب مخصص حاليًا.',
                    'Unified delivery is a future workflow; no courier or booking exists yet.',
                  ),
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: ShifaColors.textSecondary, height: 1.5),
          ),
        ),
        if (_fulfillment == 'delivery') ...[
          const SizedBox(height: ShifaSpacing.md),
          _buildAddressSelector(context),
          const SizedBox(height: ShifaSpacing.sm),
          _buildCoverage(context, groups),
        ],
      ],
    ),
  );

  Widget _buildAddressSelector(BuildContext context) {
    if (widget.previewOnly) {
      return Text(
        context.tr(
          'في وضع المعاينة، لا يتم تحميل العناوين المحفوظة من حسابك.',
          'Saved addresses are not loaded in preview mode.',
        ),
        key: const ValueKey('draft-preview-addresses-not-loaded'),
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: ShifaColors.textSecondary, height: 1.5),
      );
    }
    if (_addressesLoading) {
      return const Padding(
        padding: EdgeInsets.all(ShifaSpacing.md),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_addressError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr(
              'تعذر تحميل العناوين المحفوظة.',
              'Could not load saved addresses.',
            ),
          ),
          TextButton.icon(
            key: const ValueKey('retry-draft-addresses'),
            onPressed: _loadAddresses,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(context.tr('إعادة المحاولة', 'Retry')),
          ),
        ],
      );
    }
    if (_addresses.isEmpty) {
      return Text(
        context.tr(
          'لا توجد عناوين محفوظة. أضف عنوانًا من صفحة الحساب لاستخدامه في المراجعة.',
          'No saved addresses. Add an address in My Account to review delivery coverage.',
        ),
        key: const ValueKey('draft-no-addresses'),
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: ShifaColors.textSecondary, height: 1.5),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<int>(
          key: const ValueKey('draft-address-selector'),
          isExpanded: true,
          initialValue:
              _addresses.any((address) => address.id == _selectedAddressId)
              ? _selectedAddressId
              : null,
          decoration: InputDecoration(
            labelText: context.tr(
              'عنوان التوصيل المحفوظ',
              'Saved delivery address',
            ),
            border: const OutlineInputBorder(),
          ),
          items: [
            for (final address in _addresses)
              DropdownMenuItem(
                value: address.id,
                child: Text(
                  _addressLabel(address),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (id) => setState(() => _selectedAddressId = id),
        ),
        if (_selectedAddress case final address?)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              top: ShifaSpacing.xs,
              start: ShifaSpacing.xs,
              end: ShifaSpacing.xs,
            ),
            child: Text(
              _addressLabel(address),
              key: const ValueKey('draft-selected-address-details'),
              softWrap: true,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: ShifaColors.textSecondary, height: 1.5),
            ),
          ),
      ],
    );
  }

  Widget _buildCoverage(
    BuildContext context,
    Map<CartPharmacyIdentity, List<CartItem>> groups,
  ) {
    final address = _selectedAddress;
    return SectionCard(
      color: ShifaColors.background,
      padding: const EdgeInsets.all(ShifaSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr(
              'تغطية التوصيل حسب الصيدلية',
              'Delivery coverage by pharmacy',
            ),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: ShifaColors.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: ShifaSpacing.xs),
          if (address == null)
            Text(
              context.tr(
                'اختر عنوانًا محفوظًا للتحقق من التغطية.',
                'Select a saved address to check coverage.',
              ),
              key: const ValueKey('coverage-needs-address'),
            )
          else ...[
            if (_pharmaciesLoading) const LinearProgressIndicator(),
            for (final entry in groups.entries)
              _CoverageRow(
                item: entry.value.first,
                result: _coverageFor(entry.value.first, address),
              ),
            if (_pharmacyLoadFailures.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  key: const ValueKey('retry-draft-coverage'),
                  onPressed: _loadPharmacyProfiles,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(
                    context.tr(
                      'إعادة التحقق من التغطية',
                      'Retry coverage check',
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: ShifaSpacing.xs),
              child: Text(
                context.tr(
                  'رسوم التوصيل الموحدة غير متاحة في النظام الحالي. لا يمكن جمع رسوم الصيدليات كتقدير لمندوب واحد.',
                  'A unified delivery fee is unavailable. Individual pharmacy fees cannot be treated as the fee for one courier.',
                ),
                key: const ValueKey('combined-fee-unavailable'),
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: ShifaColors.textSecondary, height: 1.5),
              ),
            ),
          ],
        ],
      ),
    );
  }

  _CoverageResult _coverageFor(CartItem item, UserAddress address) {
    final id = item.pharmacyId;
    if (id == null || _pharmacyLoadFailures.contains(id)) {
      return const _CoverageResult.unknown();
    }
    final pharmacy = _pharmacies[id];
    if (pharmacy == null) return const _CoverageResult.unknown();
    if (!pharmacy.deliveryAvailable) return const _CoverageResult.unavailable();
    if (pharmacy.deliveryZones.isEmpty) return const _CoverageResult.unknown();
    for (final zone in pharmacy.deliveryZones) {
      if (zone.area == address.area) return _CoverageResult.covered(zone.fee);
    }
    return const _CoverageResult.uncovered();
  }

  Map<CartPharmacyIdentity, List<CartItem>> _groupByPharmacy(
    List<CartItem> items,
  ) {
    final groups = <CartPharmacyIdentity, List<CartItem>>{};
    for (final item in items) {
      groups.putIfAbsent(item.pharmacyIdentity, () => []).add(item);
    }
    return groups;
  }

  String _addressLabel(UserAddress address) =>
      '${address.street}, ${address.neighborhood}, ${address.area}, ${address.city}';
}

class _PharmacyReviewCard extends StatelessWidget {
  const _PharmacyReviewCard({required this.items, required this.subtotal});

  final List<CartItem> items;
  final double subtotal;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(
              Icons.local_pharmacy_outlined,
              color: ShifaColors.primary,
            ),
            const SizedBox(width: ShifaSpacing.xs),
            Expanded(
              child: Text(
                items.first.pharmacyName,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: ShifaColors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(items.first.pharmacyArea),
          ],
        ),
        const Divider(height: ShifaSpacing.lg),
        for (final item in items)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: ShifaSpacing.xs),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${item.medicine.name} · ${item.quantity} × ${item.unitPrice.toStringAsFixed(2)}',
                  ),
                ),
                Text(shekel(item.lineTotal)),
              ],
            ),
          ),
        const Divider(),
        Row(
          children: [
            Expanded(
              child: Text(
                context.tr('المجموع الفرعي للصيدلية', 'Pharmacy subtotal'),
              ),
            ),
            Text(
              shekel(subtotal),
              key: ValueKey(
                'pharmacy-subtotal-${items.first.pharmacyId ?? 'preview'}-${items.first.pharmacyName}',
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _CoverageResult {
  const _CoverageResult.covered(this.fee) : state = 'covered';
  const _CoverageResult.unknown() : state = 'unknown', fee = null;
  const _CoverageResult.unavailable() : state = 'unavailable', fee = null;
  const _CoverageResult.uncovered() : state = 'uncovered', fee = null;

  final String state;
  final double? fee;
}

class _CoverageRow extends StatelessWidget {
  const _CoverageRow({required this.item, required this.result});

  final CartItem item;
  final _CoverageResult result;

  @override
  Widget build(BuildContext context) {
    final status = switch (result.state) {
      'covered' => context.tr('التغطية متاحة', 'Coverage available'),
      'unavailable' => context.tr(
        'الصيدلية لا توفر التوصيل',
        'Pharmacy delivery unavailable',
      ),
      'uncovered' => context.tr(
        'العنوان خارج مناطق التوصيل',
        'Address outside delivery zones',
      ),
      _ => context.tr(
        'تعذر التحقق من التغطية',
        'Coverage could not be verified',
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(top: ShifaSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${item.pharmacyName}: $status'),
          if (result.fee != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                top: 2,
                start: ShifaSpacing.xs,
              ),
              child: Text(
                context.tr(
                  'رسوم الصيدلية: ${shekel(result.fee!)}',
                  'Pharmacy fee: ${shekel(result.fee!)}',
                ),
              ),
            ),
        ],
      ),
    );
  }
}
