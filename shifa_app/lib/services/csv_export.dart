import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

/// Turns a table on screen into a spreadsheet file.
class CsvExport {
  CsvExport._();

  /// A byte-order mark first, so Excel reads Arabic correctly.
  static Uint8List build(List<String> headers, List<List<Object?>> rows) {
    String cell(Object? value) {
      var text = value?.toString() ?? '';
      // A spreadsheet runs cells that start like a formula; keep them as text.
      if (value is! num && RegExp(r'^[=+\-@\t\r]').hasMatch(text)) {
        text = "'$text";
      }
      return text.contains(RegExp('[",\r\n]'))
          ? '"${text.replaceAll('"', '""')}"'
          : text;
    }

    final lines = [
      headers.map(cell).join(','),
      for (final row in rows) row.map(cell).join(','),
    ];
    return Uint8List.fromList(utf8.encode('\u{FEFF}${lines.join('\r\n')}'));
  }

  /// Saves or downloads the file. Returns false if the user cancelled.
  /// Tests replace this.
  static Future<bool> Function(String fileName, Uint8List bytes) save = _save;

  static Future<bool> _save(String fileName, Uint8List bytes) async {
    final path = await FilePicker.saveFile(
      fileName: fileName,
      type: FileType.custom,
      allowedExtensions: const ['csv'],
      bytes: bytes,
    );
    // The web starts a download and has no path to return.
    return kIsWeb || path != null;
  }
}
