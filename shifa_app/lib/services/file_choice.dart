import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'api_client.dart';
import 'api_http.dart';

/// A file the user picked, ready to upload.
class ChosenFile {
  const ChosenFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

/// Lets the user choose a photo or PDF. Tests can replace [pick] with a fake.
class FileChoice {
  FileChoice._();

  static const maxBytes = 5 * 1024 * 1024;

  /// Opens the file chooser. Returns null if the user cancelled. Throws [ApiException] if
  /// the file is too big or not a JPG, PNG or (when [allowPdf]) PDF.
  static Future<ChosenFile?> Function({required bool allowPdf}) pick = _pickWithPicker;

  static Future<ChosenFile?> _pickWithPicker({required bool allowPdf}) async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: [if (allowPdf) 'pdf', 'jpg', 'jpeg', 'png'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null) {
      throw const ApiException('تعذّر قراءة الملف. جرّب ملفًا آخر.');
    }
    check(file.name, bytes.length, allowPdf: allowPdf);
    return ChosenFile(name: file.name, bytes: bytes);
  }

  /// Throws [ApiException] if the file cannot be uploaded.
  static void check(String name, int size, {required bool allowPdf}) {
    final type = ApiHttp.contentTypeFor(name);
    if (type == null || (!allowPdf && type == 'application/pdf')) {
      throw ApiException(
        allowPdf
            ? 'نوع الملف غير مدعوم. استخدم JPG أو PNG أو PDF.'
            : 'نوع الملف غير مدعوم. استخدم صورة JPG أو PNG.',
      );
    }
    if (size > maxBytes) {
      throw const ApiException('حجم الملف كبير. الحد الأقصى 5 ميغابايت.');
    }
  }
}
