import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/medicine.dart';
import '../../models/pharmacy_profile.dart';
import '../../services/api_client.dart';
import '../../services/cart_store.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/async_states.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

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
    title: context.tr('الرئيسية', 'Home'),
    selectedIndex: 0,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HomeHero(
          controller: _searchController,
          onSearch: _search,
          selectedArea: _selectedArea,
          onAreaSelected: (area) =>
              setState(() => _selectedArea = area.isEmpty ? null : area),
          onCartTap: _openCart,
        ),
        const SizedBox(height: ShifaSpacing.section),
        _SectionHeading(
          title: context.tr('أدوية وعروض', 'Medicines and offers'),
          subtitle: context.tr(
            'استكشف الأدوية وقارن الأسعار بين الصيدليات.',
            'Explore medicines and compare prices between pharmacies.',
          ),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        const SectionCard(
          padding: EdgeInsets.all(ShifaSpacing.md),
          child: _OffersPreview(),
        ),
        const SizedBox(height: ShifaSpacing.lg),
        _SectionHeading(
          title: context.tr(
            'صيدليات ضمن الدليل',
            'Pharmacies in the directory',
          ),
          subtitle: _selectedArea == null
              ? context.tr(
                  'الصيدليات المسجلة في شفاء.',
                  'The pharmacies registered on Shifa.',
                )
              : context.tr(
                  'الصيدليات في منطقة $_selectedArea.',
                  'Pharmacies in $_selectedArea.',
                ),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        SectionCard(
          padding: const EdgeInsets.all(ShifaSpacing.md),
          child: _PharmacyPreview(selectedArea: _selectedArea),
        ),
        const SizedBox(height: ShifaSpacing.lg),
        _SectionHeading(
          title: context.tr('خدمات المستخدم', 'Your services'),
          subtitle: context.tr(
            'انتقل إلى أدوات شفاء المتاحة لك.',
            'Go to the Shifa tools available to you.',
          ),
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
                icon: Icons.receipt_long_outlined,
                title: context.tr('طلباتي', 'My orders'),
                subtitle: context.tr(
                  'تابع طلباتك وارفع الوصفات الطبية.',
                  'Follow your orders and upload prescriptions.',
                ),
                tint: const Color(0xFFE8F2FB),
                iconColor: const Color(0xFF5D81B9),
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.patientOrders),
              ),
              _Service(
                icon: Icons.alarm_outlined,
                title: context.tr('تذكير الأدوية', 'Medication reminders'),
                subtitle: context.tr(
                  'جدول جرعاتك وتنبيه قبل نفاد الدواء.',
                  'Schedule your doses and get warned before you run out.',
                ),
                tint: const Color(0xFFFFF3E2),
                iconColor: const Color(0xFFD99539),
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.patientReminders),
              ),
              _Service(
                icon: Icons.support_agent_rounded,
                title: context.tr('مساعد الأدوية', 'Medicine assistant'),
                subtitle: context.tr(
                  'معلومات عن الدواء من النشرة الرسمية.',
                  "Information from the medicine's official label.",
                ),
                tint: const Color(0xFFEAF6F0),
                iconColor: shifaGreen,
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.patientAssistant),
              ),
              _Service(
                icon: Icons.local_pharmacy_outlined,
                title: context.tr('دليل الصيدليات', 'Pharmacy directory'),
                subtitle: context.tr(
                  'تصفّح الصيدليات وساعات عملها وتقييماتها.',
                  'Browse pharmacies, their hours and reviews.',
                ),
                tint: const Color(0xFFE8F2FB),
                iconColor: const Color(0xFF5D81B9),
                onTap: () =>
                    Navigator.of(context)
                        .pushNamed(AppRoutes.patientPharmacies),
              ),
              _Service(
                icon: Icons.volunteer_activism_outlined,
                title: context.tr('التبرع بالأدوية', 'Donate medicines'),
                subtitle: context.tr(
                  'أرسل طلب تبرع وتابع حالة مراجعته.',
                  'Send a donation request and follow its review.',
                ),
                tint: const Color(0xFFFFF3E2),
                iconColor: const Color(0xFFD99539),
                onTap: () =>
                    Navigator.of(context)
                        .pushNamed(AppRoutes.patientMedicineDonation),
              ),
              _Service(
                icon: Icons.family_restroom_rounded,
                title: context.tr('منظّم أدوية العائلة', 'Family organizer'),
                subtitle: context.tr(
                  'نظّم مواعيد مسجلة لكل فرد من العائلة.',
                  'Organize appointments recorded for each family member.',
                ),
                tint: const Color(0xFFEAF6F0),
                iconColor: shifaGreen,
                onTap: () =>
                    Navigator.of(context)
                        .pushNamed(AppRoutes.patientFamilyOrganizer),
              ),
              _Service(
                icon: Icons.redeem_outlined,
                title: context.tr('المكافآت', 'Rewards'),
                subtitle: context.tr(
                  'اكسب نقاطًا من طلباتك وتبرعاتك.',
                  'Earn points from your orders and donations.',
                ),
                tint: const Color(0xFFF3ECFA),
                iconColor: const Color(0xFF8060A8),
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.patientRewards),
              ),
              _Service(
                icon: Icons.notifications_none_rounded,
                title: context.tr('التنبيهات', 'Notifications'),
                subtitle: context.tr(
                  'تنبيهات الجرعات ونفاد الدواء.',
                  'Dose and medicine supply alerts.',
                ),
                tint: const Color(0xFFFFF3E2),
                iconColor: const Color(0xFFD99539),
                onTap: () =>
                    Navigator.of(context)
                        .pushNamed(AppRoutes.patientNotifications),
              ),
              _Service(
                icon: Icons.person_outline_rounded,
                title: context.tr('حسابي', 'My account'),
                subtitle: context.tr(
                  'سجّل الدخول وأدر حسابك.',
                  'Sign in and manage your account.',
                ),
                tint: const Color(0xFFEEF2F7),
                iconColor: const Color(0xFF647B99),
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.patientAccount),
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
                mainAxisExtent: columns == 1 ? 128 : 158,
              ),
              itemBuilder: (context, index) =>
                  _ServiceCard(service: services[index], compact: columns == 1),
            );
          },
        ),
        const SizedBox(height: 27),
        _SectionHeading(
          title: context.tr('كيف تستخدم شفاء؟', 'How do you use Shifa?'),
          subtitle: context.tr(
            'خطوات بسيطة تساعدك على استكشاف الخيارات المتاحة.',
            'A few simple steps to explore your options.',
          ),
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

  void _retry() {
    setState(() {
      _medicines = ApiClient.fetchMedicines();
    });
  }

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
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            context.tr(
              'لا توجد أدوية للعرض حاليًا.',
              'There are no medicines to show right now.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(color: shifaMuted),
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
                        context.tr(
                          '${medicine.offerCount} عروض',
                          '${medicine.offerCount} offers',
                        ),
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
                            AppRoutes.patientMedicineDetail,
                            arguments: medicine,
                          ),
                          child: Text(
                            context.tr('تفاصيل الدواء', 'View details'),
                          ),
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

class _PharmacyPreview extends StatefulWidget {
  const _PharmacyPreview({required this.selectedArea});

  final String? selectedArea;

  @override
  State<_PharmacyPreview> createState() => _PharmacyPreviewState();
}

class _PharmacyPreviewState extends State<_PharmacyPreview> {
  late Future<List<PharmacyProfile>> _pharmacies;

  @override
  void initState() {
    super.initState();
    _pharmacies = PharmaciesApi.list();
  }

  void _retry() {
    setState(() {
      _pharmacies = PharmaciesApi.list();
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<PharmacyProfile>>(
    future: _pharmacies,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const LoadingBlock();
      }
      if (snapshot.hasError) {
        return ErrorBlock(
          message: snapshot.error is ApiException
              ? (snapshot.error! as ApiException).message
              : context.tr(
                  'تعذّر تحميل الصيدليات.',
                  'Could not load the pharmacies.',
                ),
          onRetry: _retry,
        );
      }
      final area = widget.selectedArea;
      final shown = (snapshot.data ?? const <PharmacyProfile>[])
          .where((p) => area == null || p.area == area)
          .take(6)
          .toList();
      return Wrap(
        spacing: 11,
        runSpacing: 11,
        children: [
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                context.tr(
                  'لا توجد صيدليات مسجلة في هذه المنطقة بعد.',
                  'No pharmacies are registered in this area yet.',
                ),
                style: const TextStyle(color: shifaMuted),
              ),
            ),
          for (final pharmacy in shown)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.of(context).pushNamed(
                AppRoutes.patientPharmacyDetail,
                arguments: pharmacy.id,
              ),
              child: Container(
                constraints: const BoxConstraints(minWidth: 190),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE7EFEB)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.local_pharmacy_outlined,
                      color: shifaGreen,
                    ),
                    const SizedBox(width: 9),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pharmacy.name,
                            style: const TextStyle(
                              color: shifaInk,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            pharmacy.openNow == null
                                ? pharmacy.area
                                : '${pharmacy.area} · ${pharmacy.openNow! ? context.tr('مفتوحة الآن', 'Open now') : context.tr('مغلقة الآن', 'Closed now')}',
                            style: const TextStyle(
                              color: shifaMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ActionChip(
            avatar: const Icon(Icons.arrow_back_rounded, size: 17),
            label: Text(context.tr('عرض دليل الصيدليات', 'Open the directory')),
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.patientPharmacies),
          ),
        ],
      );
    },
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
          borderRadius: BorderRadius.circular(ShifaRadii.panel),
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
              padding: EdgeInsets.all(
                mobile ? ShifaSpacing.md : ShifaSpacing.xl,
              ),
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
                    context.tr(
                      'اختيار المنطقة يغيّر الصيدليات المعروضة في هذه الصفحة فقط، ولا يغيّر نتائج البحث. لا يستخدم GPS ولا يضمن إمكانية الوصول.',
                      'The area you pick only changes the pharmacies shown on this page, not the search results. It does not use GPS and does not guarantee you can reach the pharmacy.',
                    ),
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
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.health_and_safety_outlined,
          color: Colors.white,
          size: 18,
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            context.tr(
              'منصة صحية متعددة الصيدليات',
              'A health platform for many pharmacies',
            ),
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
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
      Text(
        context.tr(
          'اعثر على دوائك،\nوقارن خياراتك بسهولة',
          'Find your medicine,\nand compare your options with ease',
        ),
        style: TextStyle(
          color: Colors.white,
          fontSize: mobile ? 30 : 39,
          height: 1.25,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 9),
      Text(
        context.tr(
          'ابحث عن الدواء، وقارن الأسعار والتوفر بين عدة صيدليات في الضفة الغربية، ثم اطلبه للاستلام أو التوصيل.',
          'Search for a medicine, compare prices and availability between pharmacies in the West Bank, then order it for pickup or delivery.',
        ),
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
    decoration: InputDecoration(
      prefixIcon: const Icon(Icons.search_rounded, color: shifaGreen),
      hintText: context.tr(
        'اكتب اسم الدواء أو المادة الفعالة',
        'Type the medicine or active ingredient',
      ),
      hintStyle: const TextStyle(color: Color(0xFF85958C), fontSize: 13),
      border: InputBorder.none,
      contentPadding: const EdgeInsets.symmetric(vertical: 13),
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
    label: Text(context.tr('ابحث وقارن', 'Search and compare')),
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
      label: Text(
        context.tr(
          'مقارنة الأسعار بين الصيدليات',
          'Compare prices between pharmacies',
        ),
      ),
      style: TextButton.styleFrom(foregroundColor: Colors.white),
    ),
  );
}

class _AreaPicker extends StatelessWidget {
  const _AreaPicker({required this.selectedArea, required this.onSelected});
  final String? selectedArea;

  /// Called with the chosen area, or an empty text to clear the choice.
  final ValueChanged<String> onSelected;

  static const _areas = ['رام الله', 'البيرة', 'نابلس', 'بيت لحم', 'الخليل'];

  Future<void> _chooseArea(BuildContext context) async {
    final area = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 12),
                child: Text(
                  sheetContext.tr('اختر المنطقة', 'Choose the area'),
                  style: const TextStyle(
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
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: shifaGreen,
                      size: 20,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        sheetContext.tr(
                          'يغيّر هذا الاختيار الصيدليات المعروضة في الصفحة الرئيسية فقط، ولا يؤثر على نتائج البحث.',
                          'This only changes the pharmacies shown on the home page. It does not affect the search results.',
                        ),
                        style: const TextStyle(
                          color: shifaDeepGreen,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.public_rounded, color: shifaGreen),
                title: Text(sheetContext.tr('كل المناطق', 'All areas')),
                selected: selectedArea == null,
                selectedTileColor: const Color(0xFFEAF6F0),
                onTap: () => Navigator.of(sheetContext).pop(''),
              ),
              for (final area in _areas)
                ListTile(
                  leading: const Icon(
                    Icons.location_on_outlined,
                    color: shifaGreen,
                  ),
                  title: Text(area),
                  selected: selectedArea == area,
                  selectedTileColor: const Color(0xFFEAF6F0),
                  trailing: selectedArea == area
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: shifaGreen,
                        )
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(area),
                ),
              const SizedBox(height: 8),
            ],
          ),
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
              selectedArea ?? context.tr('اختر المنطقة', 'Choose the area'),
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
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.shopping_basket_outlined, size: 19),
        const SizedBox(width: 7),
        Text(
          context.tr('السلة', 'Cart'),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        ),
        const SizedBox(width: 5),
        const _CartCount(),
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
      final steps = [
        (
          Icons.search_rounded,
          context.tr('ابحث', 'Search'),
          context.tr(
            'اكتب اسم الدواء أو المادة الفعالة.',
            'Type the medicine or active ingredient.',
          ),
        ),
        (
          Icons.compare_arrows_rounded,
          context.tr('قارن', 'Compare'),
          context.tr(
            'قارن الأسعار والتوفر بين عدة صيدليات.',
            'Compare prices and availability between pharmacies.',
          ),
        ),
        (
          Icons.shopping_cart_checkout_rounded,
          context.tr('اطلب', 'Order'),
          context.tr(
            'أضفه إلى السلة واطلبه للاستلام أو التوصيل.',
            'Add it to the cart and order it for pickup or delivery.',
          ),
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
          mainAxisExtent: columns == 1 ? 96 : 118,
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
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.info_outline_rounded,
          color: Color(0xFFAA7A20),
          size: 20,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            context.tr(
              'الأسعار والتوفر تحدّدها كل صيدلية وقد تتغير. تحقّق من الصيدلية مباشرة قبل اتخاذ أي قرار صحي، واستشر الطبيب أو الصيدلي.',
              'Prices and availability are set by each pharmacy and may change. Check with the pharmacy directly before any health decision, and ask your doctor or pharmacist.',
            ),
            style: const TextStyle(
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
