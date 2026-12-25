import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/motion.dart';
import '../../widgets/navigation/patient_shell.dart';
import 'patient_services.dart';

/// Every service the patient app offers, grouped, so the home page can stay short.
class ServicesScreen extends StatelessWidget {
  const ServicesScreen({super.key});

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('كل الخدمات', 'All services'),
    selectedIndex: 0,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('كل الخدمات', 'All services'),
          subtitle: context.tr(
            'كل ما تقدّمه شفاء في مكان واحد، مقسّمًا حسب ما تحتاجه.',
            'Everything Shifa offers in one place, grouped by what you need.',
          ),
        ),
        for (var i = 0; i < patientServiceGroups.length; i++)
          Reveal(
            order: i,
            child: _GroupSection(group: patientServiceGroups[i]),
          ),
      ],
    ),
  );
}

class _GroupSection extends StatelessWidget {
  const _GroupSection({required this.group});

  final PatientServiceGroup group;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: ShifaSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: ShifaSpacing.sm),
          child: Text(
            group.title(context),
            style: TextStyle(
              color: shifaDeepGreen,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        CardGrid(
          minWidth: 280,
          children: [
            for (final service in group.services)
              _ServiceCard(service: service),
          ],
        ),
      ],
    ),
  );
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service});

  final PatientService service;

  @override
  Widget build(BuildContext context) => SectionCard(
    onTap: () => Navigator.of(context).pushNamed(service.route),
    child: ConstrainedBox(
      // The same minimum height, so the cards in a row line up.
      constraints: const BoxConstraints(minHeight: 68),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: ShifaColors.primaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(service.icon, color: shifaGreen, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  service.title(context),
                  style: TextStyle(
                    color: shifaInk,
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  service.description(context),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: shifaMuted,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Directionality.of(context) == TextDirection.rtl
                ? Icons.chevron_left_rounded
                : Icons.chevron_right_rounded,
            color: shifaMuted,
          ),
        ],
      ),
    ),
  );
}
