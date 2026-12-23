import 'package:flutter/material.dart';

import '../l10n/app_locale.dart';
import '../theme_tokens.dart';
import 'motion.dart';

/// What a section shows while its data loads: grey placeholders shaped like
/// list items, with a light sweeping across them.
class LoadingBlock extends StatelessWidget {
  const LoadingBlock({super.key, this.rows = 3});

  final int rows;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.tr('جارٍ التحميل', 'Loading'),
    liveRegion: true,
    child: ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: ShifaSpacing.md),
        child: Shimmer(
          child: Column(
            children: [for (var i = 0; i < rows; i++) const SkeletonCard()],
          ),
        ),
      ),
    ),
  );
}

class ErrorBlock extends StatelessWidget {
  const ErrorBlock({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ShifaSpacing.xl),
    child: Column(
      children: [
        Icon(Icons.cloud_off_outlined, color: shifaMuted, size: 36),
        const SizedBox(height: ShifaSpacing.xs),
        Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: ShifaColors.textSecondary, height: 1.5),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: Text(context.tr('إعادة المحاولة', 'Retry')),
        ),
      ],
    ),
  );
}
