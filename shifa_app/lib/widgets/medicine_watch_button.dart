import 'package:flutter/material.dart';

import '../app/app_routes.dart';
import '../l10n/app_locale.dart';
import '../services/auth_session.dart';
import '../services/patient_api.dart';
import '../theme_tokens.dart';
import 'common_widgets.dart';

/// "Tell me when it is available" for a medicine nobody has in stock.
class MedicineWatchButton extends StatefulWidget {
  const MedicineWatchButton({super.key, required this.medicineId});

  final String medicineId;

  @override
  State<MedicineWatchButton> createState() => _MedicineWatchButtonState();
}

class _MedicineWatchButtonState extends State<MedicineWatchButton> {
  bool? _watching;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (AuthSession.instance.token == null) {
      setState(() => _watching = false);
      return;
    }
    try {
      final watching = await WatchesApi.isWatching(widget.medicineId);
      if (mounted) setState(() => _watching = watching);
    } catch (_) {
      // Show the plain button; pressing it reports any real problem.
      if (mounted) setState(() => _watching = false);
    }
  }

  Future<void> _toggle() async {
    if (AuthSession.instance.user == null) {
      await Navigator.of(context).pushNamed(AppRoutes.login);
      if (mounted) _load();
      return;
    }
    final turnOn = _watching != true;
    setState(() => _busy = true);
    try {
      if (turnOn) {
        await WatchesApi.watch(widget.medicineId);
      } else {
        await WatchesApi.unwatch(widget.medicineId);
      }
      if (!mounted) return;
      setState(() {
        _watching = turnOn;
        _busy = false;
      });
      showMessage(
        context,
        turnOn
            ? context.tr('سنُظهر لك تنبيهًا عندما يتوفر.', 'You will see an alert when it is in stock.')
            : context.tr('أوقفنا المتابعة.', 'Stopped watching.'),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final watching = _watching == true;
    return SectionCard(
      color: ShifaColors.primaryContainer,
      child: Row(
        children: [
          Icon(
            watching ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
            color: ShifaColors.primary,
          ),
          const SizedBox(width: ShifaSpacing.sm),
          Expanded(
            child: Text(
              watching
                  ? context.tr(
                      'تتابع توفر هذا الدواء. سيظهر لك تنبيه في صفحة التنبيهات عندما يتوفر.',
                      'You are watching this medicine. An alert will appear on the notifications page when it is in stock.',
                    )
                  : context.tr(
                      'غير متوفر الآن؟ فعّل التنبيه لنخبرك عندما يتوفر لدى إحدى الصيدليات.',
                      'Not in stock? Turn on the alert and we will tell you when a pharmacy has it.',
                    ),
              style: TextStyle(color: ShifaColors.textPrimary, height: 1.5),
            ),
          ),
          const SizedBox(width: ShifaSpacing.sm),
          if (_watching == null)
            const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
          else
            FilledButton.tonal(
              onPressed: _busy ? null : _toggle,
              child: Text(
                watching
                    ? context.tr('إيقاف', 'Stop')
                    : context.tr('نبّهني عند التوفر', 'Notify me'),
              ),
            ),
        ],
      ),
    );
  }
}
