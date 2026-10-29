import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/app/app_router.dart';
import 'package:shifa_app/app/app_routes.dart';
import 'package:shifa_app/models/user_profile.dart';
import 'package:shifa_app/screens/patient/account_screen.dart';
import 'package:shifa_app/screens/patient/login_screen.dart';
import 'package:shifa_app/services/auth_session.dart';
import 'package:shifa_app/widgets/navigation/patient_shell.dart';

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
    expect(find.text('الإعدادات'), findsOneWidget);
  });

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
