import 'dart:async';

import 'package:flutter/material.dart';

import 'app/app_router.dart';
import 'app/app_routes.dart';
import 'services/auth_session.dart';
import 'theme_tokens.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
  unawaited(AuthSession.instance.restoreSession());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'شفاء | Shifa',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: shifaGreen),
      scaffoldBackgroundColor: const Color(0xFFF8FBF9),
      fontFamily: 'Arial',
    ),
    initialRoute: const bool.fromEnvironment('SHIFA_CART_PREVIEW')
        ? AppRoutes.cartDesignPreview
        : AppRoutes.patientHome,
    onGenerateRoute: AppRouter.onGenerateRoute,
    builder: (context, child) => Directionality(
      textDirection: TextDirection.rtl,
      child: child ?? const SizedBox.shrink(),
    ),
  );
}
