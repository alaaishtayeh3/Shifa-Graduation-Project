import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../theme_tokens.dart';

class PlatformAdminOverviewScreen extends StatelessWidget {
  const PlatformAdminOverviewScreen({super.key});

  static const _sections = [
    (Icons.local_pharmacy_outlined, 'مراجعة الصيدليات'),
    (Icons.people_outline_rounded, 'إدارة المستخدمين'),
    (Icons.medication_outlined, 'كتالوج الأدوية'),
    (Icons.flag_outlined, 'مراجعة البلاغات'),
    (Icons.bar_chart_rounded, 'التقارير'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('مدير النظام | System Administrator'),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      actions: [
        IconButton(
          tooltip: 'العودة إلى المعاينات',
          onPressed: () => Navigator.of(context).pushNamed(AppRoutes.login),
          icon: const Icon(Icons.switch_account_outlined),
        ),
      ],
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, color: Color(0xFFE8EFEB)),
      ),
    ),
    body: Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1050),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'لوحة مدير النظام (System Administrator Dashboard)',
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              const Text(
                'معاينة أولية لمنطقة مدير النظام (System Administrator). وحدات الإدارة غير منفذة بعد.',
                style: TextStyle(color: shifaMuted, height: 1.6),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E9),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Text(
                  'وضع المعاينة فقط: لا توجد بيانات حقيقية أو إجراءات إدارية أو صلاحيات أمنية مرتبطة بهذه الشاشة.',
                  style: TextStyle(color: Color(0xFF78643D), height: 1.5),
                ),
              ),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 800
                      ? 3
                      : constraints.maxWidth >= 500
                      ? 2
                      : 1;
                  return GridView.count(
                    crossAxisCount: columns,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio: columns == 1 ? 3.3 : 1.6,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      for (final section in _sections)
                        _SectionCard(icon: section.$1, title: section.$2),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xFFE9F0EC)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(17),
      child: Row(
        children: [
          Container(
            width: 45,
            height: 45,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF6F0),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: shifaGreen),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: shifaInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'سيُنفذ لاحقاً',
                  style: TextStyle(color: shifaMuted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
