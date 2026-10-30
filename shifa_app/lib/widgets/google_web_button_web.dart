import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

import '../services/social_sign_in.dart';

/// Google's own "Continue with Google" button. When the user finishes, [onIdToken] gets the
/// ID token to send to the Shifa server.
class GoogleWebButton extends StatefulWidget {
  const GoogleWebButton({
    super.key,
    required this.clientId,
    required this.onIdToken,
    required this.onError,
  });

  final String clientId;
  final ValueChanged<String> onIdToken;
  final ValueChanged<Object> onError;

  @override
  State<GoogleWebButton> createState() => _GoogleWebButtonState();
}

class _GoogleWebButtonState extends State<GoogleWebButton> {
  StreamSubscription<GoogleSignInAuthenticationEvent>? _events;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      await initializeGoogleSignIn(widget.clientId);
      if (!mounted) return;
      _events = GoogleSignIn.instance.authenticationEvents.listen(
        _onEvent,
        onError: (Object error) {
          // Closing the account picker is not an error worth showing.
          if (error is GoogleSignInException &&
              error.code == GoogleSignInExceptionCode.canceled) {
            return;
          }
          widget.onError(error);
        },
      );
      setState(() => _ready = true);
    } catch (error) {
      if (mounted) widget.onError(error);
    }
  }

  void _onEvent(GoogleSignInAuthenticationEvent event) {
    if (event is! GoogleSignInAuthenticationEventSignIn) return;
    final token = event.user.authentication.idToken;
    if (token == null || token.isEmpty) {
      widget.onError(const SocialSignInException('Google did not return an ID token'));
      return;
    }
    widget.onIdToken(token);
  }

  @override
  void dispose() {
    _events?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: !_ready
        ? null
        : LayoutBuilder(
            builder: (context, constraints) => web.renderButton(
              configuration: web.GSIButtonConfiguration(
                type: web.GSIButtonType.standard,
                theme: web.GSIButtonTheme.outline,
                size: web.GSIButtonSize.large,
                text: web.GSIButtonText.continueWith,
                shape: web.GSIButtonShape.rectangular,
                // Google allows 400 pixels at most.
                minimumWidth: constraints.maxWidth.clamp(200, 400).toDouble(),
              ),
            ),
          ),
  );
}
