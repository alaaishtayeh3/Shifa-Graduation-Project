import 'package:flutter/material.dart';

import 'app/app_router.dart';
import 'app/app_routes.dart';
import 'theme_tokens.dart';

void main() => runApp(const MyApp());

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
    initialRoute: AppRoutes.patientHome,
    onGenerateRoute: AppRouter.onGenerateRoute,
    builder: (context, child) => Directionality(
      textDirection: TextDirection.rtl,
      child: child ?? const SizedBox.shrink(),
    ),
  );
}
