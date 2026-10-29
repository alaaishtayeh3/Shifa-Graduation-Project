import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../data/sample_catalog.dart';
import '../../models/medicine.dart';
import '../../services/api_client.dart';
import '../../services/cart_store.dart';
import '../../theme_tokens.dart';
import '../../widgets/async_states.dart';
import '../../widgets/navigation/patient_shell.dart';
import '../../widgets/sample_badge.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchController = TextEditingController();
  String? _selectedArea;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _search() => Navigator.of(context).pushNamed(
    AppRoutes.patientMedicines,
    arguments: _searchController.text.trim(),
  );

  void _openCart() => Navigator.of(context).pushNamed(AppRoutes.patientCart);

  @override
  Widget build(BuildContext context) => PatientShell(
    title: 'الرئيسية',
    selectedIndex: 0,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HomeHero(
          controller: _searchController,
          onSearch: _search,
          selectedArea: _selectedArea,
          onAreaSelected: (area) => setState(() => _selectedArea = area),
          onCartTap: _openCart,
        ),
        const SizedBox(height: 30),
        const _SectionHeading(
          title: 'أدوية وعروض تجريبية',
          subtitle: 'استكشف أمثلة الأدوية وقارن الأسعار المسجلة للعرض فقط.',
        ),
        const SizedBox(height: 14),
        const _OffersPreview(),
        const SizedBox(height: 27),
        const _SectionHeading(
          title: 'صيدليات ضمن الدليل',
          subtitle: 'أسماء ومناطق توضيحية، وليست بيانات صيدليات فعلية.',
        ),
        const SizedBox(height: 14),
        const _PharmacyPreview(),
        const SizedBox(height: 27),
        const _SectionHeading(
          title: 'خدمات المستخدم',
          subtitle: 'انتقل إلى أدوات شفاء المتاحة في هذه المعاينة.',
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 850
                ? 3
                : constraints.maxWidth >= 540
                ? 2
                : 1;
            final services = [
              _Service(
                icon: Icons.local_pharmacy_outlined,
                title: 'دليل الصيدليات',
                subtitle: 'تصفّح دليلًا تجريبيًا للصيدليات.',
                tint: const Color(0xFFE8F2FB),
                iconColor: const Color(0xFF5D81B9),
                onTap: () =>
                    Navigator.of(context)
                        .pushNamed(AppRoutes.patientPharmacies),
              ),
              _Service(
                icon: Icons.volunteer_activism_outlined,
                title: 'التبرع بالأدوية',
                subtitle: 'أضف طلبًا تجريبيًا وتابع حالة مراجعته.',
                tint: const Color(0xFFFFF3E2),
                iconColor: const Color(0xFFD99539),
                onTap: () =>
                    Navigator.of(context)
                        .pushNamed(AppRoutes.patientMedicineDonation),
              ),
              _Service(
                icon: Icons.family_restroom_rounded,
                title: 'منظّم أدوية العائلة',
                subtitle: 'نظّم مواعيد مسجلة لكل فرد من العائلة.',
                tint: const Color(0xFFEAF6F0),
                iconColor: shifaGreen,
                onTap: () =>
                    Navigator.of(context)
                        .pushNamed(AppRoutes.patientFamilyOrganizer),
              ),
              _Service(
                icon: Icons.redeem_outlined,
                title: 'المكافآت',
                subtitle: 'رصيد ونقاط تجريبية للعرض فقط.',
                tint: const Color(0xFFF3ECFA),
                iconColor: const Color(0xFF8060A8),
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.patientRewards),
              ),
              _Service(
                icon: Icons.person_outline_rounded,
                title: 'حسابي',
                subtitle: 'معاينة الحساب واختيار الدور.',
                tint: const Color(0xFFEEF2F7),
                iconColor: const Color(0xFF647B99),
                onTap: () => Navigator.of(context).pushNamed(AppRoutes.login),
              ),
            ];
            return GridView.builder(
              itemCount: services.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 13,
                mainAxisSpacing: 13,
                mainAxisExtent: columns == 1 ? 112 : 145,
              ),
              itemBuilder: (context, index) =>
                  _ServiceCard(service: services[index], compact: columns == 1),
            );
          },
        ),
        const SizedBox(height: 27),
        const _SectionHeading(
          title: 'كيف تستخدم شفاء؟',
          subtitle: 'خطوات بسيطة تساعدك على استكشاف الخيارات المتاحة.',
        ),
        const SizedBox(height: 14),
        const _StepsSection(),
        const SizedBox(height: 19),
        const _SampleDataNotice(),
      ],
    ),
  );
}

class _OffersPreview extends StatefulWidget {
  const _OffersPreview();

  @override
  State<_OffersPreview> createState() => _OffersPreviewState();
}

class _OffersPreviewState extends State<_OffersPreview> {
  late Future<List<Medicine>> _medicines;

  @override
  void initState() {
    super.initState();
    _medicines = ApiClient.fetchMedicines();
  }

  void _retry() => setState(() => _medicines = ApiClient.fetchMedicines());

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Medicine>>(
    future: _medicines,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const LoadingBlock();
      }
      if (snapshot.hasError) {
        return ErrorBlock(message: snapshot.error.toString(), onRetry: _retry);
      }
      final medicines = snapshot.data ?? const <Medicine>[];
      if (medicines.isEmpty) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'لا توجد أدوية للعرض حاليًا.',
            textAlign: TextAlign.center,
            style: TextStyle(color: shifaMuted),
          ),
        );
      }
      return LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 850
              ? 3
              : constraints.maxWidth >= 540
              ? 2
              : 1;
          return GridView.builder(
            itemCount: medicines.length,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 13,
              mainAxisSpacing: 13,
              mainAxisExtent: 176,
            ),
            itemBuilder: (context, index) {
              final medicine = medicines[index];
              return Card(
                color: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(17),
                  side: const BorderSide(color: Color(0xFFE7EFEB)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        medicine.name,
                        style: const TextStyle(
                          color: shifaInk,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        medicine.strength,
                        style: const TextStyle(color: shifaMuted, fontSize: 12),
                      ),
                      const Spacer(),
                      Text(
                        '${medicine.offerCount} عروض',
                        style: const TextStyle(
                          color: shifaDeepGreen,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        medicine.genericName,
                        style: const TextStyle(color: shifaMuted, fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton(
                          onPressed: () => Navigator.of(context).pushNamed(
                            AppRoutes.patientMedicineComparison,
                            arguments: medicine,
                          ),
                          child: const Text('قارن العروض'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    },
  );
}

class _PharmacyPreview extends StatelessWidget {
  const _PharmacyPreview();

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 11,
    runSpacing: 11,
    children: [
      for (final pharmacy in samplePharmacies)
        Container(
          constraints: const BoxConstraints(minWidth: 190),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE7EFEB)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.local_pharmacy_outlined, color: shifaGreen),
              const SizedBox(width: 9),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pharmacy.pharmacyName,
                      style: const TextStyle(
                        color: shifaInk,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${pharmacy.area} · تجريبية',
                      style: const TextStyle(color: shifaMuted, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ActionChip(
        avatar: const Icon(Icons.arrow_back_rounded, size: 17),
        label: const Text('عرض دليل الصيدليات'),
        onPressed: () =>
            Navigator.of(context).pushNamed(AppRoutes.patientPharmacies),
      ),
    ],
  );
}

class _HomeHero extends StatelessWidget {
  const _HomeHero({
    required this.controller,
    required this.onSearch,
    required this.selectedArea,
    required this.onAreaSelected,
    required this.onCartTap,
  });

  final TextEditingController controller;
  final VoidCallback onSearch;
  final String? selectedArea;
  final ValueChanged<String> onAreaSelected;
  final VoidCallback onCartTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final mobile = constraints.maxWidth < 720;
      return Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF116B4A), Color(0xFF16845B), Color(0xFF218E67)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(25),
        ),
        child: Stack(
          children: [
            Positioned(
              left: -65,
              top: -105,
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: .055),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(mobile ? 19 : 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      const _PlatformLabel(),
                      Wrap(
                        spacing: 9,
                        runSpacing: 9,
                        children: [
                          _AreaPicker(
                            selectedArea: selectedArea,
                            onSelected: onAreaSelected,
                          ),
                          _CartEntry(onTap: onCartTap),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 23),
                  if (mobile)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _HeroCopy(mobile: true),
                        const SizedBox(height: 18),
                        _SearchPanel(
                          controller: controller,
                          onSearch: onSearch,
                          mobile: true,
                        ),
                        const SizedBox(height: 11),
                        _CompareLink(onTap: onSearch),
                      ],
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          flex: 7,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _HeroCopy(mobile: false),
                              const SizedBox(height: 22),
                              _SearchPanel(
                                controller: controller,
                                onSearch: onSearch,
                                mobile: false,
                              ),
                              const SizedBox(height: 10),
                              _CompareLink(onTap: onSearch),
                            ],
                          ),
                        ),
                        const SizedBox(width: 25),
                        const Expanded(flex: 3, child: _HeroVisual()),
                      ],
                    ),
                  const SizedBox(height: 12),
                  Text(
                    'اختيار المنطقة تجريبي فقط، ولا يغيّر نتائج البحث أو دليل الصيدليات. لا يستخدم GPS ولا يضمن إمكانية الوصول.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: .78),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _PlatformLabel extends StatelessWidget {
  const _PlatformLabel();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .13),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: Colors.white.withValues(alpha: .2)),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.health_and_safety_outlined, color: Colors.white, size: 18),
        SizedBox(width: 7),
        Text(
          'منصة صحية متعددة الصيدليات',
          style: TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class _HeroCopy extends StatelessWidget {
  const _HeroCopy({required this.mobile});
  final bool mobile;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SampleBadge(compact: true),
      const SizedBox(height: 14),
      Text(
        'اعثر على دوائك،\nوقارن خياراتك بسهولة',
        style: TextStyle(
          color: Colors.white,
          fontSize: mobile ? 30 : 39,
          height: 1.25,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 9),
      Text(
        'ابحث في أمثلة الأدوية، واستكشف عروضًا توضيحية من عدة صيدليات في الضفة الغربية.',
        style: TextStyle(
          color: Colors.white.withValues(alpha: .86),
          fontSize: mobile ? 13 : 15,
          height: 1.65,
        ),
      ),
    ],
  );
}

class _SearchPanel extends StatelessWidget {
  const _SearchPanel({
    required this.controller,
    required this.onSearch,
    required this.mobile,
  });

  final TextEditingController controller;
  final VoidCallback onSearch;
  final bool mobile;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1A073D2A),
          blurRadius: 18,
          offset: Offset(0, 7),
        ),
      ],
    ),
    child: mobile
        ? Column(
            children: [
              _SearchInput(controller: controller, onSearch: onSearch),
              const SizedBox(height: 5),
              SizedBox(
                width: double.infinity,
                child: _SearchButton(onTap: onSearch),
              ),
            ],
          )
        : Row(
            children: [
              Expanded(
                child: _SearchInput(controller: controller, onSearch: onSearch),
              ),
              const SizedBox(width: 7),
              _SearchButton(onTap: onSearch),
            ],
          ),
  );
}

class _SearchInput extends StatelessWidget {
  const _SearchInput({required this.controller, required this.onSearch});
  final TextEditingController controller;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    textInputAction: TextInputAction.search,
    onSubmitted: (_) => onSearch(),
    decoration: const InputDecoration(
      prefixIcon: Icon(Icons.search_rounded, color: shifaGreen),
      hintText: 'اكتب اسم الدواء أو المادة الفعالة',
      hintStyle: TextStyle(color: Color(0xFF85958C), fontSize: 13),
      border: InputBorder.none,
      contentPadding: EdgeInsets.symmetric(vertical: 13),
    ),
  );
}

class _SearchButton extends StatelessWidget {
  const _SearchButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onTap,
    icon: const Icon(Icons.search_rounded, size: 19),
    label: const Text('ابحث وقارن'),
    style: FilledButton.styleFrom(
      backgroundColor: shifaDeepGreen,
      foregroundColor: Colors.white,
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
    ),
  );
}

class _CompareLink extends StatelessWidget {
  const _CompareLink({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.compare_arrows_rounded, size: 18),
      label: const Text('مقارنة الأسعار بين الصيدليات'),
      style: TextButton.styleFrom(foregroundColor: Colors.white),
    ),
  );
}

class _AreaPicker extends StatelessWidget {
  const _AreaPicker({required this.selectedArea, required this.onSelected});
  final String? selectedArea;
  final ValueChanged<String> onSelected;

  static const _areas = ['رام الله', 'البيرة', 'نابلس', 'بيت لحم', 'الخليل'];

  Future<void> _chooseArea(BuildContext context) async {
    final area = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsetsDirectional.fromSTEB(20, 8, 20, 12),
              child: Text(
                'اختر المنطقة',
                style: TextStyle(
                  color: shifaDeepGreen,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Container(
              margin: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 10),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF6F0),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, color: shifaGreen, size: 20),
                  SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'هذا اختيار تجريبي للعرض فقط، ولا يؤثر على نتائج البحث أو الصيدليات.',
                      style: TextStyle(color: shifaDeepGreen, height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
            for (final area in _areas)
              ListTile(
                leading: const Icon(
                  Icons.location_on_outlined,
                  color: shifaGreen,
                ),
                title: Text(area),
                subtitle: const Text('اختيار تجريبي'),
                selected: selectedArea == area,
                selectedTileColor: const Color(0xFFEAF6F0),
                trailing: selectedArea == area
                    ? const Icon(Icons.check_circle_rounded, color: shifaGreen)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(area),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (area != null) onSelected(area);
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: () => _chooseArea(context),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: .24)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.location_on_outlined,
              color: Colors.white,
              size: 19,
            ),
            const SizedBox(width: 6),
            Text(
              selectedArea == null ? 'اختر المنطقة' : '$selectedArea (تجريبي)',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: Colors.white,
              size: 18,
            ),
          ],
        ),
      ),
    ),
  );
}

class _CartEntry extends StatelessWidget {
  const _CartEntry({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onTap,
    style: OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      side: BorderSide(color: Colors.white.withValues(alpha: .3)),
      backgroundColor: Colors.white.withValues(alpha: .11),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.shopping_basket_outlined, size: 19),
        SizedBox(width: 7),
        Text(
          'السلة',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        ),
        SizedBox(width: 5),
        _CartCount(),
      ],
    ),
  );
}

class _CartCount extends StatelessWidget {
  const _CartCount();
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: CartStore.instance,
    builder: (context, _) => Container(
      constraints: const BoxConstraints(minWidth: 21, minHeight: 21),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: Text(
        '${CartStore.instance.itemCount}',
        style: const TextStyle(
          color: shifaDeepGreen,
          fontWeight: FontWeight.w800,
          fontSize: 11,
        ),
      ),
    ),
  );
}

class _HeroVisual extends StatelessWidget {
  const _HeroVisual();

  @override
  Widget build(BuildContext context) => Container(
    height: 218,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Colors.white.withValues(alpha: .15)),
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 142,
          height: 142,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .13),
            shape: BoxShape.circle,
          ),
        ),
        Container(
          width: 104,
          height: 104,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(29),
          ),
          child: const Icon(
            Icons.medication_outlined,
            color: shifaGreen,
            size: 57,
          ),
        ),
        const Positioned(
          top: 22,
          right: 23,
          child: _HeroIcon(icon: Icons.favorite_rounded),
        ),
        const Positioned(
          bottom: 24,
          left: 25,
          child: _HeroIcon(icon: Icons.compare_arrows_rounded),
        ),
      ],
    ),
  );
}

class _HeroIcon extends StatelessWidget {
  const _HeroIcon({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 43,
    height: 43,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Icon(icon, color: shifaGreen, size: 22),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 5),
      Text(
        subtitle,
        style: const TextStyle(color: shifaMuted, fontSize: 13, height: 1.5),
      ),
    ],
  );
}

class _Service {
  const _Service({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tint,
    required this.iconColor,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color tint;
  final Color iconColor;
  final VoidCallback onTap;
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service, required this.compact});
  final _Service service;
  final bool compact;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(17),
    child: InkWell(
      onTap: service.onTap,
      borderRadius: BorderRadius.circular(17),
      child: Container(
        padding: EdgeInsets.all(compact ? 14 : 17),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: const Color(0xFFE7EFEB)),
        ),
        child: Row(
          children: [
            Container(
              width: 47,
              height: 47,
              decoration: BoxDecoration(
                color: service.tint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(service.icon, color: service.iconColor, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    service.title,
                    style: const TextStyle(
                      color: shifaInk,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    service.subtitle,
                    style: const TextStyle(
                      color: shifaMuted,
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 5),
            const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Color(0xFFAAB8B0),
              size: 13,
            ),
          ],
        ),
      ),
    ),
  );
}

class _StepsSection extends StatelessWidget {
  const _StepsSection();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth > 650 ? 3 : 1;
      const steps = [
        (Icons.search_rounded, 'ابحث', 'اكتب اسم الدواء أو المادة الفعالة.'),
        (
          Icons.compare_arrows_rounded,
          'قارن',
          'استكشف عروضًا تجريبية من عدة صيدليات.',
        ),
        (
          Icons.location_on_outlined,
          'اختر المنطقة',
          'حدد منطقة تقريبية لتسهيل الاستكشاف.',
        ),
      ];
      return GridView.builder(
        itemCount: steps.length,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 12,
          mainAxisSpacing: 10,
          mainAxisExtent: columns == 1 ? 78 : 104,
        ),
        itemBuilder: (context, index) => _StepCard(
          number: index + 1,
          icon: steps[index].$1,
          title: steps[index].$2,
          subtitle: steps[index].$3,
        ),
      );
    },
  );
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.number,
    required this.icon,
    required this.title,
    required this.subtitle,
  });
  final int number;
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: const Color(0xFFF1F7F3),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      children: [
        Container(
          width: 37,
          height: 37,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: shifaGreen, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$number. $title',
                style: const TextStyle(
                  color: shifaInk,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  color: shifaMuted,
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _SampleDataNotice extends StatelessWidget {
  const _SampleDataNotice();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF8E9),
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: const Color(0xFFF2E6C8)),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, color: Color(0xFFAA7A20), size: 20),
        SizedBox(width: 9),
        Expanded(
          child: Text(
            'البيانات الظاهرة تجريبية فقط. الأسعار والتوفر وأسماء الصيدليات ليست بيانات حقيقية، واختيار المنطقة لا يعتمد على موقع فعلي.',
            style: TextStyle(
              color: Color(0xFF78643D),
              height: 1.5,
              fontSize: 12,
            ),
          ),
        ),
      ],
    ),
  );
}
