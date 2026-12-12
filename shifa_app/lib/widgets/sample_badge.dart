import 'package:flutter/material.dart';

import '../theme_tokens.dart';

class SampleBadge extends StatelessWidget {
  const SampleBadge({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: compact ? 8 : 11,
      vertical: compact ? 5 : 7,
    ),
    decoration: BoxDecoration(
      color: ShifaColors.warningContainer,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      compact ? 'بيانات تجريبية' : 'بيانات تجريبية للعرض فقط',
      style: TextStyle(
        color: ShifaColors.warning,
        fontSize: compact ? 10 : 12,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
