import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/json_helpers.dart';
import '../../models/rewards_summary.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// The patient's reward points: balance, how to earn more, and the history.
class RewardsScreen extends StatelessWidget {
  const RewardsScreen({super.key});

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('المكافآت', 'Rewards'),
    selectedIndex: 5,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('المكافآت', 'Rewards'),
          subtitle: context.tr(
            'تكسب نقاطًا عند إتمام طلباتك وعند قبول تبرعاتك بالأدوية.',
            'You earn points when your orders are completed and when your medicine donations are accepted.',
          ),
        ),
        AuthGate(
          builder: (context) => AsyncSection<RewardsSummary>(
            load: RewardsApi.summary,
            builder: (context, rewards, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionCard(
                  padding: const EdgeInsets.all(22),
                  child: Row(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: ShifaColors.primaryContainer,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.redeem_outlined,
                          color: shifaGreen,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('رصيد نقاطك', 'Your points'),
                              style: TextStyle(
                                color: shifaInk,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.tr(
                                '${rewards.balance} نقطة',
                                '${rewards.balance} points',
                              ),
                              style: TextStyle(
                                color: shifaDeepGreen,
                                fontWeight: FontWeight.w800,
                                fontSize: 24,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('كيف تكسب النقاط؟', 'How to earn points'),
                        style: TextStyle(
                          color: shifaInk,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final rule in rewards.rules)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.add_circle_outline_rounded,
                                color: shifaGreen,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  rewardReasonLabel(context, rule.reason),
                                ),
                              ),
                              Text(
                                context.tr(
                                  '+${rule.points} نقطة',
                                  '+${rule.points} points',
                                ),
                                style: TextStyle(
                                  color: shifaDeepGreen,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 4),
                      Text(
                        context.tr(
                          'لا توجد مكافآت قابلة للاستبدال بعد؛ تُجمع النقاط حاليًا فقط.',
                          'There is nothing to redeem yet; points are only collected for now.',
                        ),
                        style: TextStyle(
                          color: shifaMuted,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        context.tr('سجل النقاط', 'Points history'),
                        style: TextStyle(
                          color: shifaInk,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (rewards.history.isEmpty)
                        Text(
                          context.tr(
                            'لم تكسب نقاطًا بعد.',
                            "You haven't earned any points yet.",
                          ),
                          style: TextStyle(color: shifaMuted),
                        ),
                      for (final entry in rewards.history)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: InkWell(
                            onTap: entry.reason == 'order_completed'
                                ? () => Navigator.of(context).pushNamed(
                                    AppRoutes.patientOrderDetail,
                                    arguments: entry.refId,
                                  )
                                : null,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        rewardReasonLabel(
                                          context,
                                          entry.reason,
                                          entry.refId,
                                        ),
                                      ),
                                      Text(
                                        formatDateTime(entry.createdAt),
                                        style: TextStyle(
                                          color: shifaMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '+${entry.points}',
                                  style: TextStyle(
                                    color: shifaDeepGreen,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
