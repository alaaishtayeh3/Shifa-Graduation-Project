import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../theme_tokens.dart';
import '../common_widgets.dart';

class PatientShell extends StatelessWidget {
  const PatientShell({
    super.key,
    required this.title,
    required this.selectedIndex,
    required this.child,
  });

  final String title;
  final int selectedIndex;
  final Widget child;

  // The numbers are used by every screen as its selectedIndex, so new pages are added
  // at the end and existing ones keep their number.
  static const _destinations = <_PatientDestination>[
    _PatientDestination(
      'الرئيسية',
      'Home',
      Icons.home_outlined,
      AppRoutes.patientHome,
    ),
    _PatientDestination(
      'الأدوية',
      'Medicines',
      Icons.medication_outlined,
      AppRoutes.patientMedicines,
    ),
    _PatientDestination(
      'الصيدليات',
      'Pharmacies',
      Icons.local_pharmacy_outlined,
      AppRoutes.patientPharmacies,
    ),
    _PatientDestination(
      'التبرع بالأدوية',
      'Donate medicines',
      Icons.volunteer_activism_outlined,
      AppRoutes.patientMedicineDonation,
    ),
    _PatientDestination(
      'منظّم أدوية العائلة',
      'Family organizer',
      Icons.family_restroom_rounded,
      AppRoutes.patientFamilyOrganizer,
    ),
    _PatientDestination(
      'المكافآت',
      'Rewards',
      Icons.redeem_outlined,
      AppRoutes.patientRewards,
    ),
    _PatientDestination(
      'حسابي',
      'My account',
      Icons.person_outline_rounded,
      AppRoutes.patientAccount,
    ),
    _PatientDestination(
      'سلة المشتريات',
      'Cart',
      Icons.shopping_basket_outlined,
      AppRoutes.patientCart,
    ),
    _PatientDestination(
      'طلباتي',
      'My orders',
      Icons.receipt_long_outlined,
      AppRoutes.patientOrders,
    ),
    _PatientDestination(
      'تذكير الأدوية',
      'Medication reminders',
      Icons.alarm_outlined,
      AppRoutes.patientReminders,
    ),
    _PatientDestination(
      'مساعد الأدوية',
      'Medicine assistant',
      Icons.support_agent_rounded,
      AppRoutes.patientAssistant,
    ),
    _PatientDestination(
      'التنبيهات',
      'Notifications',
      Icons.notifications_none_rounded,
      AppRoutes.patientNotifications,
    ),
  ];

  static const _mobileDestinations = [0, 1, 2, 7];

  // What the "More" sheet on phones lists (everything not in the bottom bar).
  static const _moreDestinations = [8, 9, 10, 11, 3, 4, 5, 6];

  void _navigate(BuildContext context, int destinationIndex) {
    final route = _destinations[destinationIndex].route;
    if (destinationIndex == selectedIndex) return;
    Navigator.of(context).pushReplacementNamed(route);
  }

  void _showMore(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 10),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  context.tr('المزيد من الخدمات', 'More services'),
                  style: const TextStyle(
                    color: shifaDeepGreen,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            for (final index in _moreDestinations)
              ListTile(
                leading: Icon(_destinations[index].icon, color: shifaGreen),
                title: Text(_destinations[index].label(context)),
                selected: selectedIndex == index,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _navigate(context, index);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _pageBody({required bool mobile}) => Align(
    alignment: Alignment.topCenter,
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(mobile ? 18 : 32, 26, mobile ? 18 : 32, 36),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: child,
      ),
    ),
  );

  Widget _brand() => Row(
    children: [
      Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: shifaGreen,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(
          Icons.health_and_safety_rounded,
          color: Colors.white,
          size: 23,
        ),
      ),
      const SizedBox(width: 9),
      const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('شفاء', style: TextStyle(color: shifaDeepGreen, height: 1.1)),
          Text(
            'SHIFA',
            style: TextStyle(
              color: shifaMuted,
              fontSize: 9,
              letterSpacing: 1.6,
            ),
          ),
        ],
      ),
    ],
  );

  Widget _sidebar(BuildContext context) => SizedBox(
    width: 260,
    child: ColoredBox(
      color: Colors.white,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 22, 20, 24),
              child: _brand(),
            ),
            const Divider(height: 1, color: Color(0xFFE8EFEB)),
            // Scrolls on short windows so the list never overflows the sidebar.
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      18,
                      19,
                      18,
                      8,
                    ),
                    child: Text(
                      context.tr('مساحة المستخدم', 'Your space'),
                      style: TextStyle(
                        color: shifaMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  for (var index = 0; index < _destinations.length; index++)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 2,
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: ListTile(
                          leading: Icon(_destinations[index].icon),
                          title: Text(_destinations[index].label(context)),
                          selected: selectedIndex == index,
                          selectedColor: shifaDeepGreen,
                          selectedTileColor: const Color(0xFFEAF6F0),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          onTap: () => _navigate(context, index),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const Padding(padding: EdgeInsets.all(8), child: LanguageToggle()),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final mobile = constraints.maxWidth < 760;
      if (!mobile) {
        return Scaffold(
          backgroundColor: const Color(0xFFF8FBF9),
          body: Row(
            children: [
              _sidebar(context),
              const VerticalDivider(width: 1, color: Color(0xFFE8EFEB)),
              Expanded(
                child: Column(
                  children: [
                    AppBar(
                      title: Text(title),
                      backgroundColor: Colors.white,
                      surfaceTintColor: Colors.white,
                    ),
                    Expanded(child: _pageBody(mobile: false)),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      return Scaffold(
        backgroundColor: const Color(0xFFF8FBF9),
        appBar: AppBar(
          automaticallyImplyLeading: false,
          titleSpacing: 18,
          title: _brand(),
          actions: [
            const LanguageToggle(compact: true),
            IconButton(
              tooltip: context.tr('حسابي', 'My account'),
              onPressed: () =>
                  Navigator.of(context)
                      .pushReplacementNamed(AppRoutes.patientAccount),
              icon: const Icon(Icons.person_outline_rounded),
            ),
          ],
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, color: Color(0xFFE8EFEB)),
          ),
        ),
        body: _pageBody(mobile: true),
        bottomNavigationBar: NavigationBar(
          selectedIndex: selectedIndex <= 2
              ? selectedIndex
              : selectedIndex == 7
              ? 3
              : 4,
          onDestinationSelected: (index) {
            if (index == 4) {
              _showMore(context);
            } else {
              _navigate(context, _mobileDestinations[index]);
            }
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              label: context.tr('الرئيسية', 'Home'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.medication_outlined),
              label: context.tr('الأدوية', 'Medicines'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.local_pharmacy_outlined),
              label: context.tr('الصيدليات', 'Pharmacies'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.shopping_basket_outlined),
              label: context.tr('سلة المشتريات', 'Cart'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.more_horiz_rounded),
              label: context.tr('المزيد', 'More'),
            ),
          ],
        ),
      );
    },
  );
}

class _PatientDestination {
  const _PatientDestination(this.arabic, this.english, this.icon, this.route);
  final String arabic;
  final String english;
  final IconData icon;
  final String route;

  String label(BuildContext context) => context.tr(arabic, english);
}
