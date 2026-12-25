// Small helpers for reading the server's JSON.

int asInt(Object? value, [int fallback = 0]) => value is num ? value.toInt() : fallback;

double asDouble(Object? value, [double fallback = 0]) =>
    value is num ? value.toDouble() : fallback;

String asString(Object? value, [String fallback = '']) =>
    value is String ? value : fallback;

String? asStringOrNull(Object? value) => value is String ? value : null;

/// A date-time from the server (ISO text, UTC) in the user's time zone.
DateTime? asDateTime(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toLocal() : null;

List<Map<String, dynamic>> asMapList(Object? value) =>
    value is List ? value.whereType<Map<String, dynamic>>().toList() : const [];

/// "2026-10-30 14:05" for display, kept in one left-to-right run so that in Arabic
/// the time does not jump in front of the date.
String formatDateTime(DateTime? value) {
  if (value == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return ltr(
    '${value.year}-${two(value.month)}-${two(value.day)} ${two(value.hour)}:${two(value.minute)}',
  );
}

/// "2026-10-30" for display.
String formatDate(DateTime? value) {
  if (value == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${value.year}-${two(value.month)}-${two(value.day)}';
}

/// Keeps a date or number reading left to right when it sits inside Arabic text.
/// Without this the digits take their order from the Arabic before them and
/// 2027-03-01 is shown as 01-03-2027. Use it only for text that is displayed.
String ltr(String text) => '\u2066$text\u2069';

/// The date as the server expects it: YYYY-MM-DD.
String apiDate(DateTime value) => formatDate(value);

/// Money as shown in the app: "12.50 ₪".
String shekel(num value) => '${value.toStringAsFixed(2)} ₪';
