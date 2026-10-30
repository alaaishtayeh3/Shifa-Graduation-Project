// On the web Google only signs people in from a button it draws itself, so the login page
// uses this widget there. Everywhere else it is empty (the page has its own Google button).
export 'google_web_button_stub.dart'
    if (dart.library.js_interop) 'google_web_button_web.dart';
