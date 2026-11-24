import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/notification_preferences.dart';
import '../../services/api_client.dart';
import '../../services/auth_session.dart';
import '../../theme_tokens.dart';

class NotificationPreferencesScreen extends StatefulWidget {
  const NotificationPreferencesScreen({super.key, required this.session});

  final AuthSession session;

  @override
  State<NotificationPreferencesScreen> createState() =>
      _NotificationPreferencesScreenState();
}

class _NotificationPreferencesScreenState
    extends State<NotificationPreferencesScreen> {
  NotificationPreferences? _preferences;
  bool _loading = true;
  String? _loadError;
  String? _savingField;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final token = widget.session.token;
    if (token == null || token.isEmpty) {
      setState(() {
        _loading = false;
        _loadError = context.tr(
          'سجّل الدخول مجددًا لعرض تفضيلاتك.',
          'Sign in again to view your preferences.',
        );
      });
      return;
    }
    try {
      final preferences = await ApiClient.fetchNotificationPreferences(token);
      if (!mounted) return;
      setState(() {
        _preferences = preferences;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error.toString();
      });
    }
  }

  Future<void> _change(String field, bool value) async {
    final token = widget.session.token;
    final previous = _preferences;
    if (token == null ||
        token.isEmpty ||
        previous == null ||
        _savingField != null) {
      return;
    }

    setState(() {
      _preferences = _withValue(previous, field, value);
      _savingField = field;
    });
    try {
      final updated = await ApiClient.updateNotificationPreferences(token, {
        field: value,
      });
      if (!mounted) return;
      setState(() => _preferences = updated);
    } catch (error) {
      if (!mounted) return;
      setState(() => _preferences = previous);
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _savingField = null);
    }
  }

  NotificationPreferences _withValue(
    NotificationPreferences current,
    String field,
    bool value,
  ) => switch (field) {
    'order_updates' => current.copyWith(orderUpdates: value),
    'medication_reminders' => current.copyWith(medicationReminders: value),
    'medicine_availability' => current.copyWith(medicineAvailability: value),
    'promotions' => current.copyWith(promotions: value),
    _ => current,
  };

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF8FBF9),
    appBar: AppBar(
      title: Text(context.tr('تفضيلات الإشعارات', 'Notification preferences')),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
    ),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: shifaGreen),
                )
              : _loadError != null
              ? _LoadError(message: _loadError!, onRetry: _load)
              : _preferences == null
              ? _LoadError(
                  message: context.tr(
                    'لم نعثر على تفضيلات الإشعارات.',
                    'Notification preferences were not found.',
                  ),
                  onRetry: _load,
                )
              : _content(_preferences!),
        ),
      ),
    ),
  );

  Widget _content(NotificationPreferences preferences) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text(
        context.tr(
          'اختر أنواع الإشعارات التي ترغب في تلقيها.',
          'Choose which types of notifications you want to receive.',
        ),
        style: const TextStyle(color: shifaMuted, height: 1.5),
      ),
      if (_savingField != null) ...[
        const SizedBox(height: 14),
        const LinearProgressIndicator(color: shifaGreen),
      ],
      const SizedBox(height: 14),
      _preferenceTile(
        field: 'order_updates',
        title: context.tr('تحديثات الطلبات', 'Order updates'),
        description: context.tr(
          'إشعارات بحالة طلباتك وتغيّرها.',
          'Get updates when the status of an order changes.',
        ),
        icon: Icons.local_shipping_outlined,
        value: preferences.orderUpdates,
      ),
      _preferenceTile(
        field: 'medication_reminders',
        title: context.tr('تذكيرات الأدوية', 'Medication reminders'),
        description: context.tr(
          'تنبيهات بمواعيد الجرعات وسجلّها.',
          'Get reminders for scheduled doses and dose records.',
        ),
        icon: Icons.alarm_outlined,
        value: preferences.medicationReminders,
      ),
      _preferenceTile(
        field: 'medicine_availability',
        title: context.tr('توفر الأدوية', 'Medicine availability'),
        description: context.tr(
          'أعلمني عند توفر الأدوية.',
          'Get notified when medicines become available.',
        ),
        icon: Icons.medication_outlined,
        value: preferences.medicineAvailability,
      ),
      _preferenceTile(
        field: 'promotions',
        title: context.tr('العروض والتخفيضات', 'Promotions'),
        description: context.tr(
          'استلم إشعارات بالعروض والتخفيضات.',
          'Get updates about promotions and discounts.',
        ),
        icon: Icons.local_offer_outlined,
        value: preferences.promotions,
      ),
    ],
  );

  Widget _preferenceTile({
    required String field,
    required String title,
    required String description,
    required IconData icon,
    required bool value,
  }) => Card(
    color: Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 12),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(17),
      side: const BorderSide(color: Color(0xFFE6EFEA)),
    ),
    child: SwitchListTile.adaptive(
      key: ValueKey('notification-$field'),
      contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 8, 12, 8),
      secondary: Icon(icon, color: shifaGreen),
      title: Text(
        title,
        style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        description,
        style: const TextStyle(color: shifaMuted, height: 1.4),
      ),
      value: value,
      onChanged: _savingField == null ? (next) => _change(field, next) : null,
      activeTrackColor: shifaGreen,
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const ValueKey('retry-notification-preferences'),
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: Text(context.tr('إعادة المحاولة', 'Retry')),
          ),
        ],
      ),
    ),
  );
}
