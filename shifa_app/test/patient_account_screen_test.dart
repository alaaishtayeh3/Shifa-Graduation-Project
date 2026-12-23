import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shifa_app/app/app_router.dart';
import 'package:shifa_app/app/app_routes.dart';
import 'package:shifa_app/l10n/app_locale.dart';
import 'package:shifa_app/models/user_profile.dart';
import 'package:shifa_app/screens/patient/account_screen.dart';
import 'package:shifa_app/screens/patient/login_screen.dart';
import 'package:shifa_app/services/api_client.dart';
import 'package:shifa_app/services/auth_session.dart';
import 'package:shifa_app/widgets/navigation/patient_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('account navigation opens the patient account page', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: const PatientShell(
          title: 'Home',
          selectedIndex: 0,
          child: Text('Home content'),
        ),
      ),
    );

    await tester.tap(find.byTooltip('حسابي'));
    await tester.pumpAndSettle();

    expect(find.text('حسابي'), findsOneWidget);
    expect(find.text('لا يوجد مستخدم مسجّل الدخول.'), findsOneWidget);
    expect(find.text('طلباتي'), findsOneWidget);
    expect(find.text('وصفاتي الطبية'), findsOneWidget);
    expect(find.text('عناوين التوصيل'), findsOneWidget);
    expect(find.text('إعدادات التنبيهات'), findsOneWidget);
    expect(find.text('الأدوية المفضلة'), findsOneWidget);
    expect(find.text('تذكيرات الأدوية'), findsOneWidget);
    expect(find.text('مكافآتي'), findsOneWidget);
    expect(find.text('تغيير كلمة المرور'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);

    final logoutButton = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'تسجيل الخروج'),
    );
    expect(logoutButton.onPressed, isNull);
  });

  testWidgets('account page lays out on a wide screen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(home: PatientAccountScreen()));
    await tester.pumpAndSettle();

    expect(find.text('الملف الشخصي'), findsOneWidget);
    expect(find.text('الوضع الداكن'), findsOneWidget);
  });

  testWidgets(
    'personal information loads from profile API and saves supported changes',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final previousClient = ApiClient.httpClient;
      final requests = <http.Request>[];
      ApiClient.httpClient = MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'id': _testUser.id,
              'name': 'Patient One',
              'email': _testUser.email,
              'role': 'patient',
              'phone': '+970 599 123 456',
              'dateOfBirth': '1998-04-23',
              'avatarUrl': null,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode({
            'id': _testUser.id,
            'name': 'Updated Patient',
            'email': _testUser.email,
            'role': 'patient',
            'phone': '+970 599 123 456',
            'dateOfBirth': '1998-04-23',
            'avatarUrl': null,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      addTearDown(() => ApiClient.httpClient = previousClient);

      final session = AuthSession(
        api: _FakeAuthApi(),
        tokenStorage: _MemoryTokenStorage(),
      );
      await session.signIn(email: _testUser.email, password: 'password');
      await tester.pumpWidget(
        MaterialApp(home: PatientAccountScreen(session: session)),
      );
      await tester.pumpAndSettle();

      final personalInformation = find.text('المعلومات الشخصية');
      await tester.ensureVisible(personalInformation);
      await tester.tap(personalInformation);
      await tester.pumpAndSettle();

      expect(find.text('Patient One'), findsOneWidget);
      expect(find.text('patient@example.test'), findsOneWidget);
      expect(find.text('+970 599 123 456'), findsOneWidget);
      expect(find.text('1998-04-23'), findsOneWidget);
      expect(requests.first.url.path, endsWith('/profile'));
      expect(requests.first.headers['authorization'], 'Bearer test-token');

      await tester.tap(find.widgetWithText(FilledButton, 'تعديل المعلومات'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('profile-name')),
        'Updated Patient',
      );
      final saveButton = find.widgetWithText(FilledButton, 'حفظ التغييرات');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(requests.last.method, 'PATCH');
      expect(requests.last.url.path, endsWith('/profile'));
      expect(requests.last.headers['authorization'], 'Bearer test-token');
      expect(jsonDecode(requests.last.body), {
        'name': 'Updated Patient',
        'phone': '+970 599 123 456',
        'dateOfBirth': '1998-04-23',
        'avatarUrl': null,
      });
      expect(find.text('Updated Patient'), findsOneWidget);
      expect(find.text('تم حفظ معلوماتك الشخصية.'), findsOneWidget);
      expect(session.user?.name, 'Updated Patient');
    },
  );

  testWidgets('profile load failure has a retry that recovers', (tester) async {
    final previousClient = ApiClient.httpClient;
    var requests = 0;
    ApiClient.httpClient = MockClient((request) async {
      requests++;
      if (requests == 1) {
        return http.Response(jsonEncode({'error': 'unavailable'}), 503);
      }
      return http.Response(
        jsonEncode({
          'id': _testUser.id,
          'name': _testUser.name,
          'email': _testUser.email,
          'role': _testUser.role,
          'phone': null,
          'dateOfBirth': null,
          'avatarUrl': null,
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    addTearDown(() => ApiClient.httpClient = previousClient);

    final session = AuthSession(
      api: _FakeAuthApi(),
      tokenStorage: _MemoryTokenStorage(),
    );
    await session.signIn(email: _testUser.email, password: 'password');
    await tester.pumpWidget(
      MaterialApp(home: PatientAccountScreen(session: session)),
    );
    await tester.pumpAndSettle();

    final personalInformation = find.text('المعلومات الشخصية');
    await tester.ensureVisible(personalInformation);
    await tester.tap(personalInformation);
    await tester.pumpAndSettle();

    expect(find.text('تعذر تحميل المعلومات الشخصية.'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'إعادة المحاولة'));
    await tester.pumpAndSettle();
    expect(find.text('Patient One'), findsOneWidget);
    expect(requests, 2);
  });

  testWidgets('account shortcuts open their existing patient screens', (
    tester,
  ) async {
    final session = AuthSession(
      api: _FakeAuthApi(),
      tokenStorage: _MemoryTokenStorage(),
    );
    await session.signIn(email: _testUser.email, password: 'password');
    final observer = _AccountRouteObserver();
    await tester.pumpWidget(
      MaterialApp(
        home: PatientAccountScreen(session: session),
        navigatorObservers: [observer],
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => Scaffold(body: Text('ROUTE ${settings.name}')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    const shortcuts = {
      'طلباتي': AppRoutes.patientOrders,
      'وصفاتي الطبية': AppRoutes.patientOrders,
      'تذكيرات الأدوية': AppRoutes.patientReminders,
      'التنبيهات الصحية': AppRoutes.patientNotifications,
      'منظّم أدوية العائلة': AppRoutes.patientFamilyOrganizer,
      'مساعد الأدوية': AppRoutes.patientAssistant,
      'تبرعاتي': AppRoutes.patientMedicineDonation,
      'مكافآتي': AppRoutes.patientRewards,
    };
    for (final entry in shortcuts.entries) {
      final row = find.byWidgetPredicate(
        (widget) =>
            widget is ListTile &&
            widget.title is Text &&
            (widget.title! as Text).data == entry.key,
      );
      expect(row, findsAtLeastNWidgets(1), reason: entry.key);
      tester.widget<ListTile>(row.last).onTap!();
      await tester.pump(const Duration(milliseconds: 400));
      expect(observer.lastNamedRoute, entry.value, reason: entry.key);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets(
    'account hub remains usable on compact RTL and wide LTR layouts',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final session = AuthSession(
        api: _FakeAuthApi(),
        tokenStorage: _MemoryTokenStorage(),
      );
      await session.signIn(email: _testUser.email, password: 'password');
      await AppLocale.instance.setLanguage('ar');
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(() => AppLocale.instance.setLanguage('ar'));
      await tester.pumpWidget(
        ListenableBuilder(
          listenable: AppLocale.instance,
          builder: (context, _) => LocaleScope(
            notifier: AppLocale.instance,
            child: MaterialApp(
              locale: AppLocale.instance.locale,
              supportedLocales: const [Locale('ar'), Locale('en')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              builder: (context, child) => Directionality(
                textDirection: AppLocale.instance.isArabic
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: child!,
              ),
              home: PatientAccountScreen(session: session),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        Directionality.of(tester.element(find.text('حسابي').first)),
        TextDirection.rtl,
      );
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(1280, 900);
      await AppLocale.instance.setLanguage('en');
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        Directionality.of(tester.element(find.text('My account').first)),
        TextDirection.ltr,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('login loads profile data and logout clears it', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final session = AuthSession(
      api: _FakeAuthApi(),
      tokenStorage: _MemoryTokenStorage(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(session: session),
        onGenerateRoute: (settings) {
          if (settings.name == AppRoutes.patientHome) {
            return MaterialPageRoute<void>(
              builder: (_) => const PatientShell(
                title: 'Home',
                selectedIndex: 0,
                child: Text('Patient Dashboard'),
              ),
            );
          }
          if (settings.name == AppRoutes.patientAccount) {
            return MaterialPageRoute<void>(
              builder: (_) => PatientAccountScreen(session: session),
            );
          }
          return AppRouter.onGenerateRoute(settings);
        },
      ),
    );

    await tester.enterText(
      find.byType(TextFormField).first,
      'patient@example.test',
    );
    await tester.enterText(find.byType(TextFormField).last, 'password');
    await tester.tap(find.widgetWithText(FilledButton, 'تسجيل الدخول').first);
    await tester.pumpAndSettle();

    expect(find.text('Patient Dashboard'), findsOneWidget);
    await tester.tap(find.byTooltip('حسابي'));
    await tester.pumpAndSettle();

    expect(find.text('Patient One'), findsOneWidget);
    expect(find.text('patient@example.test'), findsOneWidget);

    final signOut = find.widgetWithText(OutlinedButton, 'تسجيل الخروج');
    await tester.ensureVisible(signOut);
    await tester.tap(signOut);
    await tester.pumpAndSettle();

    expect(find.text('Patient One'), findsNothing);
    expect(find.text('لا يوجد مستخدم مسجّل الدخول.'), findsOneWidget);
  });
}

class _AccountRouteObserver extends NavigatorObserver {
  String? lastNamedRoute;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    lastNamedRoute = route.settings.name;
    super.didPush(route, previousRoute);
  }
}

const _testUser = UserProfile(
  id: 'test-user',
  name: 'Patient One',
  email: 'patient@example.test',
  role: 'patient',
);

class _FakeAuthApi implements AuthApi {
  @override
  Future<AuthCredentials> login({
    required String email,
    required String password,
  }) async => const AuthCredentials(token: 'test-token', user: _testUser);

  @override
  Future<UserProfile> currentUser(String token) async => _testUser;
}

class _MemoryTokenStorage implements AuthTokenStorage {
  String? token;

  @override
  Future<void> delete() async => token = null;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String token) async => this.token = token;
}
