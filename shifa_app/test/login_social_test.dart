import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/app/app_routes.dart';
import 'package:shifa_app/models/social_providers.dart';
import 'package:shifa_app/models/user_profile.dart';
import 'package:shifa_app/screens/patient/login_screen.dart';
import 'package:shifa_app/services/api_client.dart';
import 'package:shifa_app/services/auth_session.dart';
import 'package:shifa_app/services/social_sign_in.dart';

const _user = UserProfile(id: '5', name: 'Sara', email: 'sara@example.test', role: 'patient');

void main() {
  Future<void> open(
    WidgetTester tester, {
    required SocialProviders providers,
    required _FakeSocialApi api,
    required _FakeDevice device,
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final session = AuthSession(
      api: _FakeAuthApi(),
      socialApi: api..providersResult = providers,
      tokenStorage: _MemoryStorage(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(session: session, socialSignIn: device),
        onGenerateRoute: (settings) => settings.name == AppRoutes.patientAccount
            ? MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('ACCOUNT PAGE')))
            : null,
      ),
    );
    await tester.pumpAndSettle();
  }

  const both = SocialProviders(googleClientId: 'g-client', facebookAppId: 'f-app');

  testWidgets('both buttons are always visible, even before the server has them set up', (tester) async {
    await open(tester, providers: SocialProviders.none, api: _FakeSocialApi(), device: _FakeDevice());

    expect(find.text('Google'), findsOneWidget);
    expect(find.text('Facebook'), findsOneWidget);
    expect(find.text('أو تابع عبر'), findsOneWidget);
  });

  testWidgets('a provider the server has not set up explains that instead of doing nothing', (tester) async {
    final api = _FakeSocialApi();
    final device = _FakeDevice()..facebookToken = 'fb-token';
    await open(
      tester,
      providers: const SocialProviders(googleClientId: 'g-client'), // Facebook is off
      api: api,
      device: device,
    );

    await tester.tap(find.text('Facebook'));
    await tester.pump();

    expect(find.textContaining('لم يُفعَّل بعد على الخادم'), findsOneWidget);
    expect(device.facebookAppIds, isEmpty);
    expect(api.sent, isEmpty);
    expect(find.text('ACCOUNT PAGE'), findsNothing);
  });

  testWidgets('Facebook: the token goes to the server and the user is signed in', (tester) async {
    final api = _FakeSocialApi();
    final device = _FakeDevice()..facebookToken = 'fb-token';
    await open(tester, providers: both, api: api, device: device);

    await tester.tap(find.text('Facebook'));
    await tester.pumpAndSettle();

    expect(device.facebookAppIds, ['f-app']);
    expect(api.sent, ['facebook:fb-token']);
    expect(find.text('ACCOUNT PAGE'), findsOneWidget);
  });

  testWidgets('Google: the ID token goes to the server and the user is signed in', (tester) async {
    final api = _FakeSocialApi();
    final device = _FakeDevice()..googleToken = 'g-token';
    await open(tester, providers: both, api: api, device: device);

    await tester.tap(find.text('Google'));
    await tester.pumpAndSettle();

    expect(device.googleClientIds, ['g-client']);
    expect(api.sent, ['google:g-token']);
    expect(find.text('ACCOUNT PAGE'), findsOneWidget);
  });

  testWidgets('closing the Facebook window changes nothing and shows no error', (tester) async {
    final api = _FakeSocialApi();
    await open(tester, providers: both, api: api, device: _FakeDevice()); // token stays null

    await tester.tap(find.text('Facebook'));
    await tester.pumpAndSettle();

    expect(api.sent, isEmpty);
    expect(find.text('ACCOUNT PAGE'), findsNothing);
    expect(find.byIcon(Icons.error_outline_rounded), findsNothing);
  });

  testWidgets('a staff email is explained instead of signing in', (tester) async {
    final api = _FakeSocialApi()..error = const ApiException('x', statusCode: 403);
    final device = _FakeDevice()..googleToken = 'g-token';
    await open(tester, providers: both, api: api, device: device);

    await tester.tap(find.text('Google'));
    await tester.pumpAndSettle();

    expect(find.text('هذا البريد يخص حساب موظف. سجّل الدخول بكلمة المرور.'), findsOneWidget);
    expect(find.text('ACCOUNT PAGE'), findsNothing);
  });

  testWidgets('a failure on the phone (plugin error) shows a friendly message', (tester) async {
    final device = _FakeDevice()..failure = const SocialSignInException('boom');
    await open(tester, providers: both, api: _FakeSocialApi(), device: device);

    await tester.tap(find.text('Facebook'));
    await tester.pumpAndSettle();

    expect(find.text('تعذّر تسجيل الدخول عبر Facebook. حاول مرة أخرى.'), findsOneWidget);
    expect(find.text('boom'), findsNothing);
  });
}

class _FakeDevice implements SocialSignIn {
  String? googleToken;
  String? facebookToken;
  SocialSignInException? failure;
  final googleClientIds = <String>[];
  final facebookAppIds = <String>[];

  @override
  Future<String?> googleIdToken(String clientId) async {
    googleClientIds.add(clientId);
    if (failure != null) throw failure!;
    return googleToken;
  }

  @override
  Future<String?> facebookAccessToken(String appId) async {
    facebookAppIds.add(appId);
    if (failure != null) throw failure!;
    return facebookToken;
  }
}

class _FakeSocialApi implements SocialAuthApi {
  SocialProviders providersResult = SocialProviders.none;
  ApiException? error;
  final sent = <String>[];

  @override
  Future<SocialProviders> providers() async => providersResult;

  @override
  Future<AuthCredentials> loginWithGoogle(String idToken) async {
    sent.add('google:$idToken');
    if (error != null) throw error!;
    return const AuthCredentials(token: 'jwt', user: _user);
  }

  @override
  Future<AuthCredentials> loginWithFacebook(String accessToken) async {
    sent.add('facebook:$accessToken');
    if (error != null) throw error!;
    return const AuthCredentials(token: 'jwt', user: _user);
  }
}

class _FakeAuthApi implements AuthApi {
  @override
  Future<AuthCredentials> login({required String email, required String password}) async =>
      const AuthCredentials(token: 'jwt', user: _user);

  @override
  Future<UserProfile> currentUser(String token) async => _user;
}

class _MemoryStorage implements AuthTokenStorage {
  String? token;

  @override
  Future<void> delete() async => token = null;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String token) async => this.token = token;
}
