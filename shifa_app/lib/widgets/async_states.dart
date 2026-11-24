import 'package:flutter/material.dart';

import '../l10n/app_locale.dart';
import '../theme_tokens.dart';

class LoadingBlock extends StatelessWidget {
  const LoadingBlock({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: ShifaSpacing.section),
    child: Center(child: CircularProgressIndicator()),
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
        const Icon(Icons.cloud_off_outlined, color: shifaMuted, size: 36),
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
