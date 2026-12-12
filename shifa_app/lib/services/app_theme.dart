import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme_tokens.dart';

/// Light or dark, remembered on this device.
class AppTheme extends ChangeNotifier {
  AppTheme._();

  static final instance = AppTheme._();
  static const _key = 'shifa.theme.dark';

  bool get isDark => ShifaColors.isDark;

  Future<void> restore() async {
    final preferences = await SharedPreferences.getInstance();
    _apply(preferences.getBool(_key) ?? false);
  }

  Future<void> setDark(bool dark) async {
    _apply(dark);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_key, dark);
  }

  void _apply(bool dark) {
    if (dark == ShifaColors.isDark) return;
    ShifaColors.isDark = dark;
    notifyListeners();
    // Widgets read the colours directly, including ones that would not rebuild
    // on their own, so every one of them is asked to build again.
    void repaint(Element element) {
      element.markNeedsBuild();
      element.visitChildren(repaint);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(repaint);
  }
}
