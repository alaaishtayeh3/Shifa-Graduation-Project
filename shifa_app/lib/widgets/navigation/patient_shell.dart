import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../theme_tokens.dart';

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

  static const _destinations = <_PatientDestination>[
    _PatientDestination('الرئيسية', Icons.home_outlined, AppRoutes.patientHome),
    _PatientDestination(
      'الأدوية',
      Icons.medication_outlined,
      AppRoutes.patientMedicines,
    ),
    _PatientDestination(
      'الصيدليات',
      Icons.local_pharmacy_outlined,
      AppRoutes.patientPharmacies,
    ),
    _PatientDestination(
      'التبرع بالأدوية',
      Icons.volunteer_activism_outlined,
      AppRoutes.patientMedicineDonation,
    ),
    _PatientDestination(
      'منظّم أدوية العائلة',
      Icons.family_restroom_rounded,
      AppRoutes.patientFamilyOrganizer,
    ),
    _PatientDestination(
      'المكافآت',
      Icons.redeem_outlined,
      AppRoutes.patientRewards,
    ),
    _PatientDestination(
      'حسابي',
      Icons.person_outline_rounded,
      AppRoutes.patientAccount,
    ),
    _PatientDestination(
      'سلة المشتريات',
      Icons.shopping_basket_outlined,
      AppRoutes.patientCart,
    ),
  ];

  static const _mobileDestinations = [0, 1, 2, 7];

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
            const Padding(
              padding: EdgeInsetsDirectional.fromSTEB(20, 8, 20, 10),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'المزيد من الخدمات',
                  style: TextStyle(
                    color: shifaDeepGreen,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            for (var index = 3; index < 6; index++)
              ListTile(
                leading: Icon(_destinations[index].icon, color: shifaGreen),
                title: Text(_destinations[index].label),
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
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(18, 19, 18, 8),
              child: Text(
                'مساحة المستخدم',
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
                    title: Text(_destinations[index].label),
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
            const Spacer(),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'بيانات الواجهات تجريبية',
                textAlign: TextAlign.center,
                style: TextStyle(color: shifaMuted, fontSize: 11),
              ),
            ),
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
            IconButton(
              tooltip: 'حسابي',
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
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              label: 'الرئيسية',
            ),
            NavigationDestination(
              icon: Icon(Icons.medication_outlined),
              label: 'الأدوية',
            ),
            NavigationDestination(
              icon: Icon(Icons.local_pharmacy_outlined),
              label: 'الصيدليات',
            ),
            NavigationDestination(
              icon: Icon(Icons.shopping_basket_outlined),
              label: 'سلة المشتريات',
            ),
            NavigationDestination(
              icon: Icon(Icons.more_horiz_rounded),
              label: 'المزيد',
            ),
          ],
        ),
      );
    },
  );
}

class _PatientDestination {
  const _PatientDestination(this.label, this.icon, this.route);
  final String label;
  final IconData icon;
  final String route;
}
