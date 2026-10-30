import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The language of the app (Arabic or English), remembered between runs.
///
/// Texts are written as pairs right where they are used:
/// `context.tr('مرحبا', 'Hello')`. Widgets that call `tr` rebuild when the language changes.
class AppLocale extends ChangeNotifier {
  AppLocale._();

  static final AppLocale instance = AppLocale._();

  static const _prefsKey = 'shifa.language';

  Locale _locale = const Locale('ar');

  Locale get locale => _locale;
  bool get isArabic => _locale.languageCode == 'ar';

  /// Loads the saved choice. Safe to call when storage is unavailable (tests, private mode).
  Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      if (saved == 'ar' || saved == 'en') {
        _locale = Locale(saved!);
        notifyListeners();
      }
    } catch (_) {
      // Keep the default (Arabic).
    }
  }

  Future<void> setLanguage(String code) async {
    if (code != 'ar' && code != 'en') return;
    if (_locale.languageCode == code) return;
    _locale = Locale(code);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, code);
    } catch (_) {
      // The choice still applies for this run.
    }
  }
}

/// Lets widgets depend on the language so they rebuild when it changes.
class LocaleScope extends InheritedNotifier<AppLocale> {
  const LocaleScope({super.key, required AppLocale super.notifier, required super.child});

  static AppLocale? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LocaleScope>()?.notifier;
}

extension TranslateContext on BuildContext {
  /// True when the app is in Arabic. Without a [LocaleScope] (some tests) it is Arabic.
  bool get isArabic => LocaleScope.maybeOf(this)?.isArabic ?? true;

  /// The Arabic text or the English text, depending on the app language.
  String tr(String arabic, String english) => isArabic ? arabic : english;
}
