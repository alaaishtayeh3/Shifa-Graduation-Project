import 'package:flutter/foundation.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Signing in with Google or Facebook did not work (not the user cancelling: that is a null result).
class SocialSignInException implements Exception {
  const SocialSignInException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// The part of Google/Facebook sign-in that happens on the device. It returns the proof
/// (a token) that the app sends to the Shifa server, which checks it and signs the user in.
abstract interface class SocialSignIn {
  /// Opens Google's account picker. Returns the ID token, or null if the user closed it.
  /// Not used on the web, where Google only starts sign-in from its own button.
  Future<String?> googleIdToken(String clientId);

  /// Opens Facebook Login. Returns the access token, or null if the user cancelled.
  Future<String?> facebookAccessToken(String appId);
}

String? _googleReadyFor;

/// Sets Google Sign-In up once per client id. [clientId] must also be one of the server's
/// `GOOGLE_CLIENT_IDS`, or the server will refuse the token.
Future<void> initializeGoogleSignIn(String clientId) async {
  if (_googleReadyFor == clientId) return;
  await GoogleSignIn.instance.initialize(
    clientId: kIsWeb ? clientId : null,
    // On Android and iOS the ID token is issued for the *web* client id.
    serverClientId: kIsWeb ? null : clientId,
  );
  _googleReadyFor = clientId;
}

class PluginSocialSignIn implements SocialSignIn {
  const PluginSocialSignIn();

  static String? _facebookReadyFor;

  @override
  Future<String?> googleIdToken(String clientId) async {
    try {
      await initializeGoogleSignIn(clientId);
      final google = GoogleSignIn.instance;
      if (!google.supportsAuthenticate()) {
        throw const SocialSignInException('Google sign-in is not supported on this platform');
      }
      final account = await google.authenticate();
      final token = account.authentication.idToken;
      if (token == null || token.isEmpty) {
        throw const SocialSignInException('Google did not return an ID token');
      }
      return token;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      throw SocialSignInException('Google sign-in failed: ${error.description ?? error.code.name}');
    } on SocialSignInException {
      rethrow;
    } catch (error) {
      throw SocialSignInException('Google sign-in failed: $error');
    }
  }

  @override
  Future<String?> facebookAccessToken(String appId) async {
    try {
      final facebook = FacebookAuth.instance;
      if (kIsWeb && _facebookReadyFor != appId) {
        await facebook.webAndDesktopInitialize(
          appId: appId,
          cookie: true,
          xfbml: true,
          version: 'v19.0',
        );
        _facebookReadyFor = appId;
      }
      final result = await facebook.login(
        permissions: const ['email', 'public_profile'],
        // "limited" login (the iOS default) gives a token the server cannot check with Facebook.
        loginTracking: LoginTracking.enabled,
      );
      switch (result.status) {
        case LoginStatus.success:
          final token = result.accessToken?.tokenString;
          if (token == null || token.isEmpty) {
            throw const SocialSignInException('Facebook did not return an access token');
          }
          return token;
        case LoginStatus.cancelled:
          return null;
        case LoginStatus.failed:
        case LoginStatus.operationInProgress:
          throw SocialSignInException('Facebook sign-in failed: ${result.message ?? result.status.name}');
      }
    } on SocialSignInException {
      rethrow;
    } catch (error) {
      throw SocialSignInException('Facebook sign-in failed: $error');
    }
  }
}
