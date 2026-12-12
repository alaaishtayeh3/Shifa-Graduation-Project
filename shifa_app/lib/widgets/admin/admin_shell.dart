import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/admin_models.dart';
import '../../services/auth_session.dart';
import '../../theme_tokens.dart';
import '../common_widgets.dart';

/// The dark ink of the administration sidebar, and the page behind the cards.
abstract final class AdminColors {
  static const sidebar = Color(0xFF0F2A20);
  static const sidebarHover = Color(0xFF1B3D30);
  static const sidebarText = Color(0xFFC3D5CC);
  static const sidebarMuted = Color(0xFF7E998C);
  static const sidebarAccent = Color(0xFF4FD1A0);
  static Color get canvas =>
      ShifaColors.isDark ? ShifaColors.background : const Color(0xFFF4F7F6);
}

/// One section of a dashboard.
class AdminTab {
  const AdminTab({
    required this.label,
    required this.icon,
    required this.body,
    this.group,
  });

  final String label;
  final IconData icon;
  final Widget body;

  /// A heading in the sidebar, shown above the first tab of each group.
  final String? group;
}

/// Responsive frame for pharmacy and platform administration dashboards:
/// a sidebar on wide screens, a rail on tablets and a bottom bar on phones.
/// Only users with one of [roles] see the content.
class AdminScaffold extends StatelessWidget {
  const AdminScaffold({
    super.key,
    required this.title,
    required this.roles,
    required this.tabs,
    this.actions = const [],
  });

  final String title;
  final Set<String> roles;
  final List<AdminTab> tabs;

  /// Extra buttons for the top bar, before the language and account buttons.
  final List<Widget> actions;

  Widget _content(BuildContext context, TabController controller) => Container(
    color: AdminColors.canvas,
    constraints: const BoxConstraints.expand(),
    child: AuthGate(
      roles: roles,
      builder: (context) => LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          // A new key per tab starts each section at the top.
          key: ValueKey('admin-tab-${controller.index}'),
          padding: EdgeInsets.all(
            constraints.maxWidth < 600 ? ShifaSpacing.md : ShifaSpacing.xl,
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: tabs[controller.index].body,
            ),
          ),
        ),
      ),
    ),
  );

  void _selectTab(TabController controller, int index) {
    if (index >= 0 && index < tabs.length && index != controller.index) {
      controller.animateTo(index, duration: Duration.zero);
    }
  }

  void _showMoreTabs(
    BuildContext context,
    TabController controller,
    int primaryCount,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var index = primaryCount; index < tabs.length; index++)
                ListTile(
                  leading: Icon(tabs[index].icon),
                  title: Text(tabs[index].label),
                  selected: controller.index == index,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _selectTab(controller, index);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _appBarActions(BuildContext context) => [
    ...actions,
    const ThemeToggle(),
    const LanguageToggle(compact: true),
    IconButton(
      tooltip: context.tr('حسابي', 'My account'),
      onPressed: () =>
          Navigator.of(context).pushNamed(AppRoutes.patientAccount),
      icon: const Icon(Icons.person_outline_rounded),
    ),
    const SizedBox(width: ShifaSpacing.xs),
  ];

  AppBar _appBar(BuildContext context, String heading) => AppBar(
    automaticallyImplyLeading: false,
    title: Text(
      heading,
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
    ),
    backgroundColor: ShifaColors.surface,
    surfaceTintColor: ShifaColors.surface,
    actions: _appBarActions(context),
    bottom: PreferredSize(
      preferredSize: Size.fromHeight(1),
      child: Divider(height: 1, color: ShifaColors.border),
    ),
  );

  Widget _brand() => const Row(
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          color: ShifaColors.primary,
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
        child: Padding(
          padding: EdgeInsets.all(7),
          child: Icon(
            Icons.health_and_safety_rounded,
            color: Colors.white,
            size: 22,
          ),
        ),
      ),
      SizedBox(width: 10),
      Text(
        'SHIFA',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 17,
          letterSpacing: 1.4,
        ),
      ),
    ],
  );

  Widget _desktopSidebar(BuildContext context, TabController controller) {
    final user = AuthSession.instance.user;
    return SizedBox(
      width: 256,
      child: Material(
        color: AdminColors.sidebar,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 16, 14),
                child: _brand(),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  children: [
                    for (var index = 0; index < tabs.length; index++) ...[
                      if (tabs[index].group != null &&
                          (index == 0 ||
                              tabs[index - 1].group != tabs[index].group))
                        Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            12,
                            14,
                            12,
                            4,
                          ),
                          child: Text(
                            tabs[index].group!,
                            style: const TextStyle(
                              color: AdminColors.sidebarMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        leading: Icon(tabs[index].icon, size: 20),
                        title: Text(tabs[index].label),
                        selected: controller.index == index,
                        iconColor: AdminColors.sidebarText,
                        textColor: AdminColors.sidebarText,
                        selectedColor: AdminColors.sidebarAccent,
                        selectedTileColor: AdminColors.sidebarHover,
                        hoverColor: AdminColors.sidebarHover,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        onTap: () => _selectTab(controller, index),
                      ),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1, color: AdminColors.sidebarHover),
              if (user != null)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 6, 10),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: AdminColors.sidebarHover,
                        child: Text(
                          user.name.characters.take(1).toString(),
                          style: const TextStyle(
                            color: AdminColors.sidebarAccent,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              roleLabel(context, user.role),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              user.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AdminColors.sidebarMuted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: context.tr('تسجيل الخروج', 'Sign out'),
                        onPressed: () => signOutAndLeave(context),
                        icon: const Icon(
                          Icons.logout_rounded,
                          color: AdminColors.sidebarText,
                          size: 19,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabletRail(BuildContext context, TabController controller) =>
      ColoredBox(
        color: AdminColors.sidebar,
        child: SafeArea(
          child: NavigationRail(
            backgroundColor: AdminColors.sidebar,
            extended: true,
            minExtendedWidth: 200,
            scrollable: true,
            selectedIndex: controller.index,
            indicatorColor: AdminColors.sidebarHover,
            selectedIconTheme: const IconThemeData(
              color: AdminColors.sidebarAccent,
            ),
            unselectedIconTheme: const IconThemeData(
              color: AdminColors.sidebarText,
            ),
            selectedLabelTextStyle: const TextStyle(
              color: AdminColors.sidebarAccent,
              fontWeight: FontWeight.w700,
              fontFamily: ShifaTypography.fontFamily,
            ),
            unselectedLabelTextStyle: const TextStyle(
              color: AdminColors.sidebarText,
              fontFamily: ShifaTypography.fontFamily,
            ),
            onDestinationSelected: (index) => _selectTab(controller, index),
            leading: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: _brand(),
            ),
            destinations: [
              for (final tab in tabs)
                NavigationRailDestination(
                  icon: Icon(tab.icon),
                  label: Text(tab.label),
                ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: tabs.length,
    child: Builder(
      builder: (context) {
        final controller = DefaultTabController.of(context);
        return AnimatedBuilder(
          animation: controller,
          builder: (context, _) => LayoutBuilder(
            builder: (context, constraints) {
              final mobile = constraints.maxWidth < ShifaBreakpoints.navigation;
              final tablet = constraints.maxWidth < 1024;
              if (mobile) {
                final primaryCount = tabs.length < 3 ? tabs.length : 3;
                final hasMore = tabs.length > primaryCount;
                return Scaffold(
                  appBar: _appBar(context, title),
                  body: _content(context, controller),
                  bottomNavigationBar: NavigationBar(
                    selectedIndex: controller.index < primaryCount
                        ? controller.index
                        : primaryCount,
                    onDestinationSelected: (index) {
                      if (hasMore && index == primaryCount) {
                        _showMoreTabs(context, controller, primaryCount);
                      } else {
                        _selectTab(controller, index);
                      }
                    },
                    destinations: [
                      for (var index = 0; index < primaryCount; index++)
                        NavigationDestination(
                          icon: Icon(tabs[index].icon),
                          label: tabs[index].label,
                        ),
                      if (hasMore)
                        NavigationDestination(
                          icon: const Icon(Icons.more_horiz_rounded),
                          label: context.tr('المزيد', 'More'),
                        ),
                    ],
                  ),
                );
              }
              return Scaffold(
                body: Row(
                  children: [
                    if (tablet)
                      _tabletRail(context, controller)
                    else
                      _desktopSidebar(context, controller),
                    Expanded(
                      child: Scaffold(
                        appBar: _appBar(context, title),
                        body: _content(context, controller),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    ),
  );
}

/// Ends the session and returns to the sign-in page.
Future<void> signOutAndLeave(BuildContext context) async {
  final sure = await confirmAction(
    context,
    title: context.tr('تسجيل الخروج', 'Sign out'),
    message: context.tr(
      'هل تريد تسجيل الخروج من لوحة الإدارة؟',
      'Sign out of the administration dashboard?',
    ),
    confirmLabel: context.tr('خروج', 'Sign out'),
  );
  if (!sure || !context.mounted) return;
  try {
    await AuthSession.instance.signOut();
    if (context.mounted) {
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
    }
  } catch (error) {
    if (context.mounted) showError(context, error);
  }
}
