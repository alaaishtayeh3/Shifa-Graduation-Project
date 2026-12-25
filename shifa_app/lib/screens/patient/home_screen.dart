import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/medicine.dart';
import '../../models/order.dart';
import '../../models/pharmacy_catalog.dart';
import '../../models/pharmacy_profile.dart';
import '../../models/platform_models.dart';
import '../../models/reminder.dart';
import '../../services/api_client.dart';
import '../../services/auth_session.dart';
import '../../services/patient_api.dart';
import '../../services/platform_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/motion.dart';
import '../../widgets/visuals.dart';
import '../../widgets/async_states.dart';
import '../../widgets/navigation/patient_shell.dart';
import 'patient_services.dart';

/// The patient's start page: search, what needs attention today, shortcuts,
/// medicines with offers and pharmacies.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _search() => Navigator.of(context).pushNamed(
    AppRoutes.patientMedicines,
    arguments: _searchController.text.trim(),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AuthSession.instance,
    builder: (context, _) {
      final session = AuthSession.instance;
      final isPatient =
          session.isAuthenticated && session.user?.role == 'patient';
      return PatientShell(
        title: context.tr('الرئيسية', 'Home'),
        selectedIndex: 0,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Reveal(
              child: _HomeHero(
                controller: _searchController,
                onSearch: _search,
                name: session.isAuthenticated ? session.user?.name : null,
              ),
            ),
            const SizedBox(height: ShifaSpacing.lg),
            if (isPatient)
              const Reveal(order: 1, child: _TodaySection())
            else if (!session.isAuthenticated)
              const Reveal(order: 1, child: _GuestBanner()),
            const SizedBox(height: ShifaSpacing.lg),
            const Reveal(order: 2, child: _Shortcuts()),
            const SizedBox(height: ShifaSpacing.section),
            const Reveal(order: 3, child: _SmartAssistants()),
            const SizedBox(height: ShifaSpacing.section),
            const Reveal(order: 4, child: _MedicinesSection()),
            const SizedBox(height: ShifaSpacing.section),
            const Reveal(order: 5, child: _PharmaciesSection()),
            if (!session.isAuthenticated) ...[
              const SizedBox(height: ShifaSpacing.section),
              const Reveal(order: 6, child: _HowItWorks()),
            ],
            const SizedBox(height: ShifaSpacing.lg),
            const _Disclaimer(),
          ],
        ),
      );
    },
  );
}

// ---------------------------------------------------------------- shared pieces

/// Lays [children] out in as many equal columns as fit, never narrower than [minWidth].
class _Columns extends StatelessWidget {
  const _Columns({required this.children, this.minWidth = 290});

  final List<Widget> children;
  final double minWidth;

  static const _gap = 13.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = (constraints.maxWidth / minWidth).floor().clamp(1, 3);
      return Column(
        children: [
          for (var start = 0; start < children.length; start += columns) ...[
            if (start > 0) const SizedBox(height: _gap),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < columns; i++) ...[
                    if (i > 0) const SizedBox(width: _gap),
                    Expanded(
                      child: start + i < children.length
                          ? children[start + i]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(color: shifaMuted, fontSize: 13, height: 1.5),
            ),
          ],
        ),
      ),
      if (actionLabel != null)
        TextButton(onPressed: onAction, child: Text(actionLabel!)),
    ],
  );
}

/// How many medicine or pharmacy cards the page lists: fewer on a phone, to keep it short.
int _cardsShown(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 600 ? 4 : 6;

BoxDecoration _cardDecoration({double radius = 17, Color? color}) =>
    BoxDecoration(
      color: color ?? ShifaColors.surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: ShifaColors.border),
      boxShadow: ShifaShadows.card,
    );

class _Pill extends StatelessWidget {
  const _Pill(this.text, {required this.color, this.icon});

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

// ------------------------------------------------------------------------- hero

class _HomeHero extends StatelessWidget {
  const _HomeHero({
    required this.controller,
    required this.onSearch,
    required this.name,
  });

  final TextEditingController controller;
  final VoidCallback onSearch;

  /// The signed-in person's name, or null for a guest.
  final String? name;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final mobile = constraints.maxWidth < 720;
      final first = (name ?? '').trim().split(RegExp(r'\s+')).first;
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _HeroLabel(
                    icon: first.isEmpty
                        ? Icons.health_and_safety_outlined
                        : Icons.waving_hand_outlined,
                    text: first.isEmpty
                        ? context.tr(
                            'منصة صحية متعددة الصيدليات',
                            'A health platform for many pharmacies',
                          )
                        : context.tr('مرحبًا، $first', 'Hello, $first'),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    context.tr(
                      'اعثر على دوائك،\nوقارن خياراتك بسهولة',
                      'Find your medicine,\nand compare your options with ease',
                    ),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: mobile ? 28 : 37,
                      height: 1.25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    context.tr(
                      'قارن الأسعار والتوفر بين صيدليات الضفة الغربية، واطلب للاستلام أو التوصيل.',
                      'Compare prices and availability across West Bank pharmacies, then order for pickup or delivery.',
                    ),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: .86),
                      fontSize: mobile ? 13 : 15,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 20),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: _SearchPanel(
                      controller: controller,
                      onSearch: onSearch,
                      mobile: mobile,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 16,
                    runSpacing: 6,
                    children: [
                      _Trust(
                        Icons.compare_arrows_rounded,
                        context.tr('مقارنة الأسعار', 'Compare prices'),
                      ),
                      _Trust(
                        Icons.local_shipping_outlined,
                        context.tr('استلام أو توصيل', 'Pickup or delivery'),
                      ),
                      _Trust(
                        Icons.verified_user_outlined,
                        context.tr(
                          'وصفاتك بموافقة الصيدلي',
                          'Prescriptions approved by a pharmacist',
                        ),
                      ),
                    ],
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

class _HeroLabel extends StatelessWidget {
  const _HeroLabel({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .13),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: Colors.white.withValues(alpha: .2)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white, size: 17),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            text,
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

class _Trust extends StatelessWidget {
  const _Trust(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: Colors.white.withValues(alpha: .9)),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          text,
          style: TextStyle(
            color: Colors.white.withValues(alpha: .9),
            fontSize: 12,
          ),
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
      color: ShifaColors.surface,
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
      hintStyle: TextStyle(color: ShifaColors.textSecondary, fontSize: 13),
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
      backgroundColor: ShifaColors.brandDeep,
      foregroundColor: Colors.white,
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
    ),
  );
}

// ------------------------------------------------------- today (signed-in patient)

/// A card with an icon, a small label, the main line and a second line.
class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.label,
    required this.value,
    this.subtitle,
    this.onTap,
    this.actions = const [],
    this.accent,
    this.loading = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? subtitle;
  final VoidCallback? onTap;
  final List<Widget> actions;
  final Color? accent;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final color = accent ?? shifaGreen;
    return Material(
      color: ShifaColors.surface,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          constraints: const BoxConstraints(minHeight: 104),
          padding: const EdgeInsets.all(15),
          decoration: _cardDecoration(),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: color, size: 23),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(color: shifaMuted, fontSize: 12),
                    ),
                    const SizedBox(height: 3),
                    if (loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    else ...[
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: shifaInk,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: shifaMuted,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                      if (actions.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(spacing: 8, children: actions),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What needs the patient's attention now: the next dose, the current order and the
/// latest announcement.
class _TodaySection extends StatefulWidget {
  const _TodaySection();

  @override
  State<_TodaySection> createState() => _TodaySectionState();
}

class _TodaySectionState extends State<_TodaySection> {
  late Future<List<TodayDose>> _doses;
  late Future<List<OrderSummary>> _orders;
  late Future<List<Announcement>> _announcements;
  bool _logging = false;

  @override
  void initState() {
    super.initState();
    _loadDoses();
    _loadOrders();
    _announcements = PlatformApi.announcements();
  }

  // Block bodies, so passing them to setState does not hand it a Future.
  void _loadDoses() {
    _doses = RemindersApi.today().then((r) => r.doses);
  }

  void _loadOrders() {
    _orders = OrdersApi.list();
  }

  Future<void> _take(TodayDose dose) async {
    if (_logging) return;
    setState(() => _logging = true);
    try {
      await RemindersApi.logDose(
        dose.scheduleId,
        time: dose.time,
        status: 'taken',
      );
      if (mounted) setState(_loadDoses);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is ApiException
                  ? error.message
                  : context.tr(
                      'تعذّر تسجيل الجرعة. حاول مرة أخرى.',
                      'Could not save the dose. Please try again.',
                    ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _logging = false);
    }
  }

  Widget _doseCard() => FutureBuilder<List<TodayDose>>(
    future: _doses,
    builder: (context, snapshot) {
      final label = context.tr('جرعتك القادمة', 'Your next dose');
      if (snapshot.connectionState != ConnectionState.done) {
        return _InfoCard(
          icon: Icons.alarm_outlined,
          label: label,
          value: '',
          loading: true,
        );
      }
      void open() =>
          Navigator.of(context).pushNamed(AppRoutes.patientReminders);
      if (snapshot.hasError) {
        return _InfoCard(
          icon: Icons.alarm_outlined,
          label: label,
          value: context.tr('تعذّر التحميل', 'Could not load'),
          subtitle: context.tr('اضغط لإعادة المحاولة', 'Tap to try again'),
          accent: ShifaColors.error,
          onTap: () => setState(_loadDoses),
        );
      }
      final doses = snapshot.data ?? const <TodayDose>[];
      final pending = doses.where((d) => d.status == 'pending').toList()
        ..sort((a, b) {
          if (a.overdue != b.overdue) return a.overdue ? -1 : 1;
          return a.time.compareTo(b.time);
        });
      if (doses.isEmpty) {
        return _InfoCard(
          icon: Icons.alarm_outlined,
          label: label,
          value: context.tr('لا جرعات اليوم', 'No doses today'),
          subtitle: context.tr(
            'أضف تذكيرًا لدوائك حتى لا تنسى جرعاتك.',
            'Add a reminder so you never miss a dose.',
          ),
          onTap: open,
        );
      }
      if (pending.isEmpty) {
        return _InfoCard(
          icon: Icons.check_circle_outline_rounded,
          label: label,
          value: context.tr('أنهيت جرعات اليوم', "Today's doses are done"),
          subtitle: context.tr(
            'سُجّلت كل جرعات اليوم.',
            "All of today's doses are recorded.",
          ),
          accent: ShifaColors.success,
          onTap: open,
        );
      }
      final next = pending.first;
      final more = pending.length - 1;
      final details = [
        next.time,
        if (next.dosage != null && next.dosage!.isNotEmpty) next.dosage!,
        if (next.overdue) context.tr('متأخرة', 'Overdue'),
        if (more > 0) context.tr('و$more أخرى اليوم', '$more more today'),
      ].join(' · ');
      return _InfoCard(
        icon: Icons.alarm_outlined,
        label: label,
        value: next.medicineName,
        subtitle: details,
        accent: next.overdue ? ShifaColors.warning : shifaGreen,
        onTap: open,
        actions: [
          FilledButton.tonal(
            onPressed: _logging ? null : () => _take(next),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            child: Text(context.tr('تناولتها', 'Taken')),
          ),
        ],
      );
    },
  );

  Widget _orderCard() => FutureBuilder<List<OrderSummary>>(
    future: _orders,
    builder: (context, snapshot) {
      final label = context.tr('طلبك الحالي', 'Your current order');
      if (snapshot.connectionState != ConnectionState.done) {
        return _InfoCard(
          icon: Icons.receipt_long_outlined,
          label: label,
          value: '',
          loading: true,
        );
      }
      if (snapshot.hasError) {
        return _InfoCard(
          icon: Icons.receipt_long_outlined,
          label: label,
          value: context.tr('تعذّر التحميل', 'Could not load'),
          subtitle: context.tr('اضغط لإعادة المحاولة', 'Tap to try again'),
          accent: ShifaColors.error,
          onTap: () => setState(_loadOrders),
        );
      }
      final current = (snapshot.data ?? const <OrderSummary>[])
          .where(
            (o) => !const [
              'completed',
              'rejected',
              'cancelled',
            ].contains(o.status),
          )
          .toList();
      if (current.isEmpty) {
        return _InfoCard(
          icon: Icons.receipt_long_outlined,
          label: label,
          value: context.tr('لا طلبات حالية', 'No current orders'),
          subtitle: context.tr(
            'ابحث عن دوائك واطلبه من أقرب صيدلية.',
            'Find your medicine and order it from a nearby pharmacy.',
          ),
          onTap: () =>
              Navigator.of(context).pushNamed(AppRoutes.patientMedicines),
        );
      }
      final order = current.first;
      final more = current.length - 1;
      return _InfoCard(
        icon: Icons.receipt_long_outlined,
        label: label,
        value: order.pharmacyName ?? '#${order.id}',
        subtitle: [
          orderStatusLabel(context, order.status),
          '₪${order.total.toStringAsFixed(2)}',
          if (more > 0) context.tr('و$more أخرى', '$more more'),
        ].join(' · '),
        accent: orderStatusColor(order.status),
        onTap: () =>
            Navigator.of(context)
                .pushNamed(AppRoutes.patientOrderDetail, arguments: order.id),
      );
    },
  );

  Widget _announcementCard() => FutureBuilder<List<Announcement>>(
    future: _announcements,
    builder: (context, snapshot) {
      // Not essential: nothing is shown while loading, on an error or when there is none.
      final items = snapshot.data;
      if (items == null || items.isEmpty) return const SizedBox.shrink();
      final latest = items.first;
      return _InfoCard(
        icon: Icons.campaign_outlined,
        label: context.tr('إعلان من شفاء', 'Announcement from Shifa'),
        value: latest.title,
        subtitle: latest.body,
        accent: ShifaColors.info,
        onTap: () => showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(latest.title),
            content: Text(latest.body),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(dialogContext.tr('إغلاق', 'Close')),
              ),
            ],
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _SectionHeading(
        title: context.tr('اليوم عندك', 'Your day'),
        subtitle: context.tr(
          'ما يحتاج انتباهك الآن.',
          'What needs your attention now.',
        ),
      ),
      const SizedBox(height: 12),
      _Columns(children: [_doseCard(), _orderCard(), _announcementCard()]),
    ],
  );
}

class _GuestBanner extends StatelessWidget {
  const _GuestBanner();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: _cardDecoration(color: ShifaColors.primaryContainer),
    child: Wrap(
      spacing: 18,
      runSpacing: 14,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.person_outline_rounded, color: shifaGreen),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(
                        'سجّل الدخول لتتابع طلباتك وتذكيراتك',
                        'Sign in to follow your orders and reminders',
                      ),
                      style: TextStyle(
                        color: shifaDeepGreen,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.tr(
                        'يمكنك البحث والمقارنة بدون حساب. الحساب لإتمام الطلبات وحفظ تذكيرات الأدوية.',
                        'You can search and compare without an account. An account lets you place orders and keep medication reminders.',
                      ),
                      style: TextStyle(
                        color: shifaDeepGreen,
                        fontSize: 12.5,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            FilledButton(
              onPressed: () => Navigator.of(context).pushNamed(AppRoutes.login),
              child: Text(context.tr('تسجيل الدخول', 'Sign in')),
            ),
            OutlinedButton(
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.register),
              child: Text(context.tr('إنشاء حساب', 'Create account')),
            ),
          ],
        ),
      ],
    ),
  );
}

// --------------------------------------------------------------------- shortcuts

class _Shortcuts extends StatelessWidget {
  const _Shortcuts();

  @override
  Widget build(BuildContext context) {
    final items = homeServices;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeading(
          title: context.tr('خدمات شفاء', 'Shifa services'),
          subtitle: context.tr(
            'الأكثر استخدامًا، وباقي الخدمات في "كل الخدمات".',
            'The most used ones; the rest are under "All services".',
          ),
          actionLabel: context.tr('كل الخدمات', 'All services'),
          onAction: () =>
              Navigator.of(context).pushNamed(AppRoutes.patientServices),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          decoration: _cardDecoration(),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Eight tiles: one row on a wide screen, two full rows of four otherwise.
              final columns = constraints.maxWidth >= 760 ? 8 : 4;
              final width = constraints.maxWidth / columns;
              return Wrap(
                children: [
                  for (final service in items)
                    SizedBox(
                      width: width,
                      child: _ShortcutTile(
                        icon: service.icon,
                        label: service.title(context),
                        onTap: () =>
                            Navigator.of(context).pushNamed(service.route),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ smart assistants

/// The four AI helpers, side by side, so they are easy to find.
class _SmartAssistants extends StatelessWidget {
  const _SmartAssistants();

  static const _items = <(IconData, String, String, String, String, String)>[
    (
      Icons.health_and_safety_outlined,
      'المساعد الصحي',
      'Health assistant',
      'أعراض، أعشاب، أدوية، ومتى تراجع الطبيب.',
      'Symptoms, herbs, medicines, and when to see a doctor.',
      AppRoutes.patientHealthAssistant,
    ),
    (
      Icons.restaurant_outlined,
      'مساعد الوجبات',
      'Meal assistant',
      'صوّر وجبتك واعرف سعراتها وفوائدها.',
      'Snap your meal to see its calories and benefits.',
      AppRoutes.patientMealAssistant,
    ),
    (
      Icons.document_scanner_outlined,
      'قراءة الوصفة',
      'Read a prescription',
      'صوّر وصفتك ونجد أدويتها في الصيدليات.',
      'Snap a prescription; we find its medicines.',
      AppRoutes.patientPrescriptionReader,
    ),
    (
      Icons.vaccines_outlined,
      'مساعد التطعيمات',
      'Vaccine assistant',
      'جدول طفلك، والجرعة القادمة، وما بعد اللقاح.',
      "Your child's schedule, next dose and aftercare.",
      AppRoutes.patientVaccinations,
    ),
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _SectionHeading(
        title: context.tr('مساعدات شفاء الذكية', 'Shifa smart assistants'),
        subtitle: context.tr(
          'بالذكاء الاصطناعي، وبلغة بسيطة. للتوعية فقط ولا تغني عن الطبيب أو الصيدلي.',
          'AI-powered, in simple language. For guidance only; they do not replace a doctor or pharmacist.',
        ),
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 1000
              ? 4
              : constraints.maxWidth >= 520
              ? 2
              : 1;
          const gap = 13.0;
          final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final (icon, ar, en, descAr, descEn, route) in _items)
                SizedBox(
                  width: width,
                  child: _AssistantCard(
                    icon: icon,
                    title: context.tr(ar, en),
                    description: context.tr(descAr, descEn),
                    onTap: () => Navigator.of(context).pushNamed(route),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );
}

class _AssistantCard extends StatelessWidget {
  const _AssistantCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Ink(
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration(),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [ShifaColors.brandAccent, ShifaColors.brandDeep],
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: shifaInk,
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: 14,
                        color: ShifaColors.brandAccent,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: shifaMuted,
                      fontSize: 12.5,
                      height: 1.45,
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

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: ShifaColors.primaryContainer,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: shifaGreen, size: 25),
          ),
          const SizedBox(height: 7),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: shifaInk,
              fontSize: 12,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}

// --------------------------------------------------------------------- medicines

class _MedicinesSection extends StatefulWidget {
  const _MedicinesSection();

  @override
  State<_MedicinesSection> createState() => _MedicinesSectionState();
}

class _MedicinesSectionState extends State<_MedicinesSection> {
  late Future<List<Medicine>> _medicines;

  @override
  void initState() {
    super.initState();
    _medicines = ApiClient.fetchMedicines();
  }

  void _retry() => setState(() {
    _medicines = ApiClient.fetchMedicines();
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _SectionHeading(
        title: context.tr('أدوية وعروض', 'Medicines and offers'),
        subtitle: context.tr(
          'الأدوية المتوفرة أولًا. قارن الأسعار بين الصيدليات.',
          'Available medicines first. Compare prices between pharmacies.',
        ),
        actionLabel: context.tr('عرض كل الأدوية', 'See all medicines'),
        onAction: () =>
            Navigator.of(context).pushNamed(AppRoutes.patientMedicines),
      ),
      const SizedBox(height: 12),
      FutureBuilder<List<Medicine>>(
        future: _medicines,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const LoadingBlock();
          }
          if (snapshot.hasError) {
            return ErrorBlock(
              message: snapshot.error is ApiException
                  ? (snapshot.error! as ApiException).message
                  : context.tr(
                      'تعذّر تحميل الأدوية.',
                      'Could not load the medicines.',
                    ),
              onRetry: _retry,
            );
          }
          final medicines = [...(snapshot.data ?? const <Medicine>[])]
            ..sort((a, b) => b.offerCount.compareTo(a.offerCount));
          if (medicines.isEmpty) {
            return _EmptyNote(
              context.tr(
                'لا توجد أدوية للعرض حاليًا.',
                'There are no medicines to show right now.',
              ),
            );
          }
          return _Columns(
            children: [
              for (final medicine in medicines.take(_cardsShown(context)))
                _MedicineCard(medicine: medicine),
            ],
          );
        },
      ),
    ],
  );
}

class _MedicineCard extends StatelessWidget {
  const _MedicineCard({required this.medicine});

  final Medicine medicine;

  @override
  Widget build(BuildContext context) {
    final available = medicine.offerCount > 0;
    return Material(
      color: ShifaColors.surface,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: () => Navigator.of(context)
            .pushNamed(AppRoutes.patientMedicineDetail, arguments: medicine),
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: _cardDecoration(),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CategoryThumb(category: medicine.category, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            medicine.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: shifaInk,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        if (medicine.requiresPrescription)
                          _Pill(
                            context.tr('وصفة', 'Rx'),
                            color: ShifaColors.warning,
                            icon: Icons.description_outlined,
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      medicine.strength,
                      style: TextStyle(color: shifaMuted, fontSize: 12),
                    ),
                    Text(
                      medicine.genericName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: shifaMuted, fontSize: 11),
                    ),
                    const Spacer(),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        Text(
                          !available
                              ? context.tr(
                                  'غير متوفر حاليًا',
                                  'Not available now',
                                )
                              : medicine.offerCount == 1
                              ? context.tr('عرض واحد', '1 offer')
                              : context.tr(
                                  '${medicine.offerCount} عروض',
                                  '${medicine.offerCount} offers',
                                ),
                          style: TextStyle(
                            color: available ? shifaDeepGreen : shifaMuted,
                            fontWeight: FontWeight.w800,
                            fontSize: available ? 16 : 13,
                          ),
                        ),
                        if (available)
                          FilledButton.tonal(
                            onPressed: () => Navigator.of(context).pushNamed(
                              AppRoutes.patientMedicineComparison,
                              arguments: medicine,
                            ),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                            ),
                            child: Text(context.tr('قارن الأسعار', 'Compare')),
                          ),
                      ],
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
}

// ---------------------------------------------------------------------- pharmacies

class _PharmaciesSection extends StatefulWidget {
  const _PharmaciesSection();

  @override
  State<_PharmaciesSection> createState() => _PharmaciesSectionState();
}

class _PharmaciesSectionState extends State<_PharmaciesSection> {
  late Future<List<PharmacyProfile>> _pharmacies;
  String? _area;

  @override
  void initState() {
    super.initState();
    _pharmacies = PharmaciesApi.list();
  }

  void _retry() => setState(() {
    _pharmacies = PharmaciesApi.list();
  });

  /// The areas that have the most pharmacies (taken from the real list).
  List<String> _areasOf(List<PharmacyProfile> all) {
    final counts = <String, int>{};
    for (final p in all) {
      if (p.area.trim().isEmpty) continue;
      counts[p.area] = (counts[p.area] ?? 0) + 1;
    }
    final areas = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return areas.take(6).toList();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _SectionHeading(
        title: context.tr('صيدليات ضمن الدليل', 'Pharmacies in the directory'),
        subtitle: context.tr(
          'الصيدليات المسجلة في شفاء. تصفّح حسب المنطقة.',
          'The pharmacies registered on Shifa. Browse by area.',
        ),
        actionLabel: context.tr('عرض الدليل', 'Open the directory'),
        onAction: () =>
            Navigator.of(context).pushNamed(AppRoutes.patientPharmacies),
      ),
      const SizedBox(height: 12),
      FutureBuilder<List<PharmacyProfile>>(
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
          final all = snapshot.data ?? const <PharmacyProfile>[];
          final areas = _areasOf(all);
          final shown =
              all.where((p) => _area == null || p.area == _area).toList()
                ..sort((a, b) {
                  final open =
                      (b.openNow == true ? 1 : 0) - (a.openNow == true ? 1 : 0);
                  if (open != 0) return open;
                  return (b.averageRating ?? 0).compareTo(a.averageRating ?? 0);
                });
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (areas.length > 1) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(
                          label: Text(context.tr('كل المناطق', 'All areas')),
                          selected: _area == null,
                          onSelected: (_) => setState(() => _area = null),
                        ),
                      ),
                      for (final area in areas)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoiceChip(
                            label: Text(area),
                            selected: _area == area,
                            onSelected: (_) => setState(() => _area = area),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (shown.isEmpty)
                _EmptyNote(
                  context.tr(
                    'لا توجد صيدليات مسجلة في هذه المنطقة بعد.',
                    'No pharmacies are registered in this area yet.',
                  ),
                )
              else
                _Columns(
                  children: [
                    for (final pharmacy in shown.take(_cardsShown(context)))
                      _PharmacyCard(pharmacy: pharmacy),
                  ],
                ),
            ],
          );
        },
      ),
    ],
  );
}

class _PharmacyCard extends StatelessWidget {
  const _PharmacyCard({required this.pharmacy});

  final PharmacyProfile pharmacy;

  @override
  Widget build(BuildContext context) {
    final open = pharmacy.openNow;
    final services = [
      for (final key in pharmacy.services)
        if (pharmacyServices[key] != null) pharmacyServices[key]!,
    ];
    return Material(
      color: ShifaColors.surface,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: () => Navigator.of(context)
            .pushNamed(AppRoutes.patientPharmacyDetail, arguments: pharmacy.id),
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: ShifaColors.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.local_pharmacy_outlined,
                      color: shifaGreen,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pharmacy.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: shifaInk,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          pharmacy.area,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: shifaMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 11),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (open != null)
                    _Pill(
                      open
                          ? context.tr('مفتوحة الآن', 'Open now')
                          : context.tr('مغلقة الآن', 'Closed now'),
                      color: open ? ShifaColors.success : shifaMuted,
                      icon: Icons.schedule_rounded,
                    ),
                  if (pharmacy.ratingCount > 0 &&
                      pharmacy.averageRating != null)
                    _Pill(
                      '${pharmacy.averageRating!.toStringAsFixed(1)} (${pharmacy.ratingCount})',
                      color: ShifaColors.warning,
                      icon: Icons.star_rounded,
                    ),
                  if (pharmacy.deliveryAvailable)
                    _Pill(
                      context.tr('توصيل', 'Delivery'),
                      color: ShifaColors.info,
                      icon: Icons.local_shipping_outlined,
                    ),
                  for (final (arabic, english) in services.take(2))
                    _Pill(context.tr(arabic, english), color: shifaGreen),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: _cardDecoration(),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(color: shifaMuted),
    ),
  );
}

// -------------------------------------------------------------------- how it works

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeading(
          title: context.tr('كيف تستخدم شفاء؟', 'How do you use Shifa?'),
          subtitle: context.tr('ثلاث خطوات بسيطة.', 'Three simple steps.'),
        ),
        const SizedBox(height: 12),
        _Columns(
          minWidth: 250,
          children: [
            for (var i = 0; i < steps.length; i++)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: ShifaColors.primaryContainer,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: ShifaColors.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(steps[i].$1, color: shifaGreen, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${i + 1}. ${steps[i].$2}',
                            style: TextStyle(
                              color: shifaInk,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            steps[i].$3,
                            style: TextStyle(
                              color: shifaMuted,
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Disclaimer extends StatelessWidget {
  const _Disclaimer();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: ShifaColors.warningContainer,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: ShifaColors.border),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, color: ShifaColors.warning, size: 20),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            context.tr(
              'الأسعار والتوفر تحدّدها كل صيدلية وقد تتغير. تحقّق من الصيدلية مباشرة قبل اتخاذ أي قرار صحي، واستشر الطبيب أو الصيدلي.',
              'Prices and availability are set by each pharmacy and may change. Check with the pharmacy directly before any health decision, and ask your doctor or pharmacist.',
            ),
            style: TextStyle(
              color: ShifaColors.warning,
              height: 1.5,
              fontSize: 12,
            ),
          ),
        ),
      ],
    ),
  );
}
