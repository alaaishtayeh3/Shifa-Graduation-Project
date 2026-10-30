import 'package:flutter/material.dart';

import '../l10n/app_locale.dart';
import 'json_helpers.dart';

class RewardEntry {
  const RewardEntry({
    required this.id,
    required this.points,
    required this.reason,
    required this.refId,
    this.createdAt,
  });

  factory RewardEntry.fromJson(Map<String, dynamic> json) => RewardEntry(
    id: asInt(json['id']),
    points: asInt(json['points']),
    reason: asString(json['reason']),
    refId: asInt(json['refId']),
    createdAt: asDateTime(json['createdAt']),
  );

  final int id;
  final int points;

  /// `order_completed` or `donation_accepted`.
  final String reason;
  final int refId;
  final DateTime? createdAt;
}

class RewardRule {
  const RewardRule({required this.reason, required this.points});

  factory RewardRule.fromJson(Map<String, dynamic> json) =>
      RewardRule(reason: asString(json['reason']), points: asInt(json['points']));

  final String reason;
  final int points;
}

class RewardsSummary {
  const RewardsSummary({required this.balance, required this.rules, required this.history});

  factory RewardsSummary.fromJson(Map<String, dynamic> json) => RewardsSummary(
    balance: asInt(json['balance']),
    rules: asMapList(json['rules']).map(RewardRule.fromJson).toList(),
    history: asMapList(json['history']).map(RewardEntry.fromJson).toList(),
  );

  final int balance;
  final List<RewardRule> rules;
  final List<RewardEntry> history;
}

String rewardReasonLabel(BuildContext context, String reason, [int? refId]) => switch (reason) {
  'order_completed' => refId == null
      ? context.tr('إتمام طلب', 'Completed order')
      : context.tr('إتمام الطلب رقم $refId', 'Completed order #$refId'),
  'donation_accepted' => refId == null
      ? context.tr('قبول تبرع', 'Accepted donation')
      : context.tr('قبول التبرع رقم $refId', 'Accepted donation #$refId'),
  _ => reason,
};
