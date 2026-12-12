import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_locale.dart';
import '../models/reminder.dart';
import 'auth_session.dart';
import 'browser_notifications_stub.dart'
    if (dart.library.js_interop) 'browser_notifications_web.dart'
    as browser;
import 'patient_api.dart';

/// Shows a browser notification when a dose is due, while the app is open.
/// It cannot ring once the page is closed, and phone builds have no support yet.
class DoseReminder extends ChangeNotifier {
  DoseReminder({
    this.supported,
    Future<bool> Function()? askPermission,
    void Function(String title, String body)? show,
    Future<List<TodayDose>> Function()? todaysDoses,
  }) : _askPermission = askPermission ?? browser.requestNotificationPermission,
       _show = show ?? browser.showNotification,
       _todaysDoses =
           todaysDoses ?? (() async => (await RemindersApi.today()).doses);

  static final DoseReminder instance = DoseReminder();

  static const _key = 'shifa.dose_notifications';

  /// Overrides the platform answer in tests.
  final bool? supported;
  final Future<bool> Function() _askPermission;
  final void Function(String title, String body) _show;
  final Future<List<TodayDose>> Function() _todaysDoses;

  bool _enabled = false;
  Timer? _timer;
  final Set<String> _announced = {};

  bool get isSupported => supported ?? browser.notificationsSupported;
  bool get enabled => _enabled;

  Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_key) == true && isSupported) _start();
    } catch (_) {
      // Stays off.
    }
  }

  /// False when the browser refused permission.
  Future<bool> setEnabled(bool value) async {
    if (value && !await _askPermission()) return false;
    value ? _start() : _stop();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, value);
    } catch (_) {}
    return true;
  }

  void _start() {
    _enabled = true;
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => check(DateTime.now()),
    );
    unawaited(check(DateTime.now()));
    notifyListeners();
  }

  void _stop() {
    _enabled = false;
    _timer?.cancel();
    _timer = null;
    notifyListeners();
  }

  /// Announces each pending dose once, within an hour of its time.
  Future<void> check(DateTime now) async {
    if (!_enabled) return;
    // Signed out: there is nothing of anyone's to read.
    if (AuthSession.instance.user?.role != 'patient') return;
    final List<TodayDose> doses;
    try {
      doses = await _todaysDoses();
    } catch (_) {
      return;
    }
    final arabic = AppLocale.instance.isArabic;
    for (final dose in doses) {
      if (dose.status != 'pending') continue;
      final parts = dose.time.split(':');
      final hour = int.tryParse(parts.first);
      final minute = parts.length > 1 ? int.tryParse(parts[1]) : null;
      if (hour == null || minute == null) continue;
      final due = DateTime(now.year, now.month, now.day, hour, minute);
      final late = now.difference(due);
      if (late.isNegative || late > const Duration(hours: 1)) continue;
      if (!_announced.add('${dose.scheduleId}-${due.toIso8601String()}')) {
        continue;
      }
      _show(
        arabic ? 'موعد الدواء' : 'Medicine time',
        '${dose.medicineName} · ${dose.time}',
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
