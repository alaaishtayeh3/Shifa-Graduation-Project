import 'package:flutter/material.dart';

import '../l10n/app_locale.dart';
import '../theme_tokens.dart';

/// The green side panel shared by the welcome and login pages.
class AuthBrandPanel extends StatelessWidget {
  const AuthBrandPanel({
    super.key,
    this.showBackgroundImage = false,
    this.staff = false,
  });

  /// Says what the dashboards do instead of what the patient app does.
  final bool staff;

  final bool showBackgroundImage;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [Color(0xFF116B4A), Color(0xFF16845B), Color(0xFF218E67)],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (showBackgroundImage) ...[
          Opacity(
            opacity: 0.6,
            child: Image.asset(
              'assets/images/pharmacist_background.png',
              fit: BoxFit.cover,
              alignment: Alignment.center,
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xCC116B4A),
                  Color(0xB316845B),
                  Color(0xCC218E67),
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
            ),
          ),
          const ColoredBox(color: Color(0x26FFFFFF)),
        ],
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(56),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AuthBrandMark(
                  onDark: true,
                  transparentLogo: showBackgroundImage,
                ),
                const Spacer(),
                Text(
                  staff
                      ? context.tr('لوحة إدارة\nشفاء', 'Shifa\nmanagement')
                      : context.tr(
                          'اعثر على دوائك،\nوقارن خياراتك بسهولة',
                          'Find your medicine,\ncompare your options',
                        ),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 38,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  context.tr(
                    'منصة صحية تجمع صيدليات الضفة الغربية في مكان واحد.',
                    'A health platform bringing West Bank pharmacies together in one place.',
                  ),
                  style: const TextStyle(
                    color: Color(0xFFD7EFE4),
                    fontSize: 16,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 32),
                if (staff) ...[
                  _Feature(
                    Icons.receipt_long_outlined,
                    context.tr(
                      'الطلبات والوصفات الطبية',
                      'Orders and prescriptions',
                    ),
                  ),
                  _Feature(
                    Icons.inventory_2_outlined,
                    context.tr('المخزون والأسعار', 'Stock and prices'),
                  ),
                  _Feature(
                    Icons.bar_chart_rounded,
                    context.tr('التقارير والتبرعات', 'Reports and donations'),
                  ),
                ] else ...[
                  _Feature(
                    Icons.compare_arrows_rounded,
                    context.tr(
                      'قارن الأسعار والتوفر بين الصيدليات',
                      'Compare prices and stock across pharmacies',
                    ),
                  ),
                  _Feature(
                    Icons.local_shipping_outlined,
                    context.tr(
                      'اطلب للاستلام أو التوصيل',
                      'Order for pickup or delivery',
                    ),
                  ),
                  _Feature(
                    Icons.alarm_outlined,
                    context.tr(
                      'تذكيرات الأدوية ومنظّم أدوية العائلة',
                      'Medication reminders and a family organizer',
                    ),
                  ),
                ],
                const Spacer(),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _Feature extends StatelessWidget {
  const _Feature(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: Colors.white, fontSize: 15),
          ),
        ),
      ],
    ),
  );
}

class AuthBrandMark extends StatelessWidget {
  const AuthBrandMark({
    super.key,
    required this.onDark,
    this.transparentLogo = false,
  });

  final bool onDark;
  final bool transparentLogo;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (transparentLogo)
        SizedBox(
          width: 48,
          height: 48,
          child: Image.asset(
            'assets/images/shifa_logo.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        )
      else
        Container(
          width: 48,
          height: 48,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: onDark ? Colors.white : shifaGreen,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Image.asset(
            'assets/images/shifa_logo.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),
      const SizedBox(width: 10),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'شفاء',
            style: TextStyle(
              color: onDark ? Colors.white : shifaDeepGreen,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              height: 1.1,
              fontFamily: 'Cairo',
              fontFamilyFallback: const [
                'Noto Sans Arabic',
                'Noto Naskh Arabic',
                'sans-serif',
              ],
            ),
          ),
          Text(
            'SHIFA',
            style: TextStyle(
              color: onDark ? const Color(0xFFD7EFE4) : shifaMuted,
              fontSize: 10,
              letterSpacing: 1.8,
              fontFamily: 'Cairo',
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ],
  );
}
