import 'package:flutter/widgets.dart';

/// Only does something on the web (see google_web_button.dart).
class GoogleWebButton extends StatelessWidget {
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
  Widget build(BuildContext context) => const SizedBox.shrink();
}
