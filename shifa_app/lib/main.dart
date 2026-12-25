import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app/app_router.dart';
import 'app/app_routes.dart';
import 'l10n/app_locale.dart';
import 'services/api_client.dart';
import 'services/app_theme.dart';
import 'services/auth_session.dart';
import 'services/cart_store.dart';
import 'services/dose_reminder.dart';
import 'services/favorites_store.dart';
import 'theme_tokens.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Started before the first frame so the welcome page knows a saved session is being checked
  // and does not flash its buttons at someone who is already signed in.
  unawaited(AuthSession.instance.restoreSession());
  unawaited(ApiClient.wakeUp());
  runApp(const MyApp());
  unawaited(AppLocale.instance.restore());
  unawaited(AppTheme.instance.restore());
  unawaited(CartStore.instance.restore());
  unawaited(FavoritesStore.instance.restore());
  unawaited(DoseReminder.instance.restore());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([AppLocale.instance, AppTheme.instance]),
    builder: (context, _) => LocaleScope(
      notifier: AppLocale.instance,
      child: MaterialApp(
        title: 'شفاء | Shifa',
        debugShowCheckedModeBanner: false,
        // Arabic runs right to left and English left to right; the localizations
        // below set the direction from the chosen language.
        locale: AppLocale.instance.locale,
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ShifaTheme.current(),
        initialRoute: const bool.fromEnvironment('SHIFA_CART_PREVIEW')
            ? AppRoutes.cartDesignPreview
            : AppRoutes.welcome,
        onGenerateRoute: AppRouter.onGenerateRoute,
      ),
    ),
  );
}
