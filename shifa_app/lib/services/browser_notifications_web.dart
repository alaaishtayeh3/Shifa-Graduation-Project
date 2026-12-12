import 'dart:js_interop';

import 'package:web/web.dart' as web;

bool get notificationsSupported => true;

Future<bool> requestNotificationPermission() async {
  try {
    final result = await web.Notification.requestPermission().toDart;
    return result.toDart == 'granted';
  } catch (_) {
    return false;
  }
}

void showNotification(String title, String body) {
  try {
    if (web.Notification.permission == 'granted') {
      web.Notification(title, web.NotificationOptions(body: body));
    }
  } catch (_) {
    // Some mobile browsers refuse notifications from a page.
  }
}
