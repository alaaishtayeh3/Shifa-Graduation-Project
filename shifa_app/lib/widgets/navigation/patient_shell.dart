import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../services/app_theme.dart';
import '../../theme_tokens.dart';
import '../admin/admin_shell.dart' show AdminColors;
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
    _PatientDestination(
      'الإرشادات',
      'Guidelines',
      Icons.menu_book_outlined,
      AppRoutes.patientGuidelines,
    ),
    _PatientDestination(
      'منتجات صحية وتجميلية',
      'Health and beauty',
      Icons.spa_outlined,
      AppRoutes.patientHealthProducts,
    ),
  ];

  /// How the sidebar groups the destinations: heading and their numbers.
  static const _groups = <(String, String, List<int>)>[
    ('تصفّح', 'Browse', [0, 1, 2, 13]),
    ('طلباتك', 'Your orders', [7, 8]),
    ('صحتك', 'Your health', [9, 4, 10, 12]),
    ('المجتمع', 'Community', [3, 5]),
    ('حسابك', 'Your account', [11, 6]),
  ];

  static const _mobileDestinations = [0, 1, 2, 7];

  // What the "More" sheet on phones lists (everything not in the bottom bar).
  static const _moreDestinations = [8, 9, 10, 11, 12, 13, 3, 4, 5, 6];

  int get _compactSelectedIndex {
    final primaryIndex = _mobileDestinations.indexOf(selectedIndex);
    return primaryIndex < 0 ? 4 : primaryIndex;
  }

  void _selectCompactDestination(BuildContext context, int index) {
    if (index == 4) {
      _showMore(context);
    } else {
      _navigate(context, _mobileDestinations[index]);
    }
  }

  void _navigate(BuildContext context, int destinationIndex) {
    final route = _destinations[destinationIndex].route;
    if (destinationIndex == selectedIndex) return;
    Navigator.of(context).pushReplacementNamed(route);
  }

  void _showMore(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 10),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    context.tr('المزيد من الخدمات', 'More services'),
                    style: TextStyle(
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
              ListenableBuilder(
                listenable: AppTheme.instance,
                builder: (context, _) => SwitchListTile(
                  secondary: const Icon(
                    Icons.dark_mode_outlined,
                    color: ShifaColors.primary,
                  ),
                  title: Text(context.tr('الوضع الداكن', 'Dark mode')),
                  value: AppTheme.instance.isDark,
                  onChanged: AppTheme.instance.setDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pageBody({required bool mobile}) => Align(
    alignment: Alignment.topCenter,
    child: SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        mobile ? 18 : 32,
        26,
        mobile ? 18 : 32,
        36,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: child,
      ),
    ),
  );

  Widget _tabletRail(BuildContext context) => ColoredBox(
    color: ShifaColors.surface,
    child: SafeArea(
      child: NavigationRail(
        minWidth: 76,
        selectedIndex: _compactSelectedIndex,
        labelType: NavigationRailLabelType.selected,
        selectedIconTheme: IconThemeData(color: ShifaColors.primaryDark),
        unselectedIconTheme: IconThemeData(color: ShifaColors.textSecondary),
        onDestinationSelected: (index) =>
            _selectCompactDestination(context, index),
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(top: ShifaSpacing.md),
          child: Icon(
            Icons.health_and_safety_rounded,
            color: ShifaColors.primary,
            size: 30,
          ),
        ),
        destinations: [
          NavigationRailDestination(
            icon: const Icon(Icons.home_outlined),
            label: Text(context.tr('الرئيسية', 'Home')),
          ),
          NavigationRailDestination(
            icon: const Icon(Icons.medication_outlined),
            label: Text(context.tr('الأدوية', 'Medicines')),
          ),
          NavigationRailDestination(
            icon: const Icon(Icons.local_pharmacy_outlined),
            label: Text(context.tr('الصيدليات', 'Pharmacies')),
          ),
          NavigationRailDestination(
            icon: const Icon(Icons.shopping_basket_outlined),
            label: Text(context.tr('سلة المشتريات', 'Cart')),
          ),
          NavigationRailDestination(
            icon: const Icon(Icons.more_horiz_rounded),
            label: Text(context.tr('المزيد', 'More')),
          ),
        ],
      ),
    ),
  );

  Widget _brand({bool onDark = false}) => Row(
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
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'شفاء',
            style: TextStyle(
              color: onDark ? Colors.white : shifaDeepGreen,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
          Text(
            'SHIFA',
            style: TextStyle(
              color: onDark ? AdminColors.sidebarMuted : shifaMuted,
              fontSize: 9,
              letterSpacing: 1.6,
            ),
          ),
        ],
      ),
    ],
  );

  Widget _sidebar(BuildContext context) => SizedBox(
    width: 256,
    child: Material(
      color: AdminColors.sidebar,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 16, 10),
              child: _brand(onDark: true),
            ),
            // Scrolls on short windows so the list never overflows the sidebar.
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                children: [
                  for (final (arabic, english, indexes) in _groups) ...[
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        12,
                        8,
                        12,
                        2,
                      ),
                      child: Text(
                        context.tr(arabic, english),
                        style: const TextStyle(
                          color: AdminColors.sidebarMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    for (final index in indexes)
                      ListTile(
                        dense: true,
                        visualDensity: const VisualDensity(vertical: -4),
                        leading: Icon(_destinations[index].icon, size: 20),
                        title: Text(_destinations[index].label(context)),
                        selected: selectedIndex == index,
                        iconColor: AdminColors.sidebarText,
                        textColor: AdminColors.sidebarText,
                        selectedColor: AdminColors.sidebarAccent,
                        selectedTileColor: AdminColors.sidebarHover,
                        hoverColor: AdminColors.sidebarHover,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        onTap: () => _navigate(context, index),
                      ),
                  ],
                ],
              ),
            ),
            const Divider(height: 1, color: AdminColors.sidebarHover),
            Padding(
              padding: const EdgeInsets.all(6),
              child: Theme(
                data: Theme.of(context).copyWith(
                  textButtonTheme: TextButtonThemeData(
                    style: TextButton.styleFrom(
                      foregroundColor: AdminColors.sidebarText,
                    ),
                  ),
                ),
                child: const LanguageToggle(),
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
      final mobile = constraints.maxWidth < ShifaBreakpoints.navigation;
      final tablet = constraints.maxWidth < ShifaBreakpoints.wide;
      if (!mobile) {
        return Scaffold(
          backgroundColor: ShifaColors.background,
          body: Row(
            children: [
              if (tablet) ...[
                _tabletRail(context),
                VerticalDivider(width: 1, color: ShifaColors.border),
              ] else ...[
                _sidebar(context),
                VerticalDivider(width: 1, color: ShifaColors.border),
              ],
              Expanded(
                child: Column(
                  children: [
                    AppBar(
                      title: Text(title),
                      backgroundColor: ShifaColors.surface,
                      surfaceTintColor: ShifaColors.surface,
                      actions: [
                        IconButton(
                          tooltip: context.tr('التنبيهات', 'Notifications'),
                          onPressed: () => _navigate(context, 11),
                          icon: const Icon(Icons.notifications_none_rounded),
                        ),
                        const ThemeToggle(),
                        if (tablet) ...[
                          const LanguageToggle(compact: true),
                          IconButton(
                            tooltip: context.tr('حسابي', 'My account'),
                            onPressed: () => Navigator.of(context)
                                .pushReplacementNamed(AppRoutes.patientAccount),
                            icon: const Icon(Icons.person_outline_rounded),
                          ),
                        ],
                      ],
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
        backgroundColor: ShifaColors.background,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          titleSpacing: 18,
          title: _brand(),
          actions: [
            IconButton(
              tooltip: context.tr('التنبيهات', 'Notifications'),
              onPressed: () => _navigate(context, 11),
              icon: const Icon(Icons.notifications_none_rounded),
            ),
            const LanguageToggle(compact: true),
            IconButton(
              tooltip: context.tr('حسابي', 'My account'),
              onPressed: () =>
                  Navigator.of(context)
                      .pushReplacementNamed(AppRoutes.patientAccount),
              icon: const Icon(Icons.person_outline_rounded),
            ),
          ],
          backgroundColor: ShifaColors.surface,
          surfaceTintColor: ShifaColors.surface,
          bottom: PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, color: ShifaColors.border),
          ),
        ),
        body: _pageBody(mobile: true),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _compactSelectedIndex,
          onDestinationSelected: (index) =>
              _selectCompactDestination(context, index),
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
