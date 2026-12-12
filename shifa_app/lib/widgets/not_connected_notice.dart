import 'package:flutter/material.dart';

import '../theme_tokens.dart';
import 'common_widgets.dart';

/// Says plainly that a screen is not wired to the server yet, so nobody takes
/// its content or buttons for the real thing.
class NotConnectedNotice extends StatelessWidget {
  const NotConnectedNotice(this.message, {super.key})
    : icon = Icons.construction_rounded;

  /// The same look for any other warning the reader must not miss.
  const NotConnectedNotice.warning(this.message, {super.key})
    : icon = Icons.warning_amber_rounded;

  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) => SectionCard(
    color: ShifaColors.warningContainer,
    borderColor: ShifaColors.warningContainer,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: ShifaColors.warning),
        const SizedBox(width: ShifaSpacing.sm),
        Expanded(child: Text(message, style: const TextStyle(height: 1.5))),
      ],
    ),
  );
}
