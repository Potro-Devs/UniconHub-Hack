import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

class FileExchange {
  static Future<Map<String, dynamic>?> readJson() async {
    final result = await FilePicker.pickFile(type: FileType.any);
    if (result == null) return null;
    if ((await result.length() ?? 0) > 5 * 1024 * 1024) {
      throw const FormatException('Elige un paquete de Axi de hasta 5 MB.');
    }
    final bytes = await result.readAsBytes();
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map) {
      throw const FormatException('El paquete no es válido.');
    }
    return Map<String, dynamic>.from(decoded);
  }

  static Future<void> shareJson(Map<String, dynamic> value, String name) async {
    final bytes = Uint8List.fromList(utf8.encode(jsonEncode(value)));
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(bytes, mimeType: 'application/json', name: name),
        ],
        fileNameOverrides: [name],
      ),
    );
  }

  static Future<void> shareBytes(
    Uint8List bytes,
    String name,
    String mime,
  ) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: mime, name: name)],
        fileNameOverrides: [name],
      ),
    );
  }

  static Future<void> saveBytes(
    Uint8List bytes,
    String name,
    String mime,
  ) async {
    await FilePicker.saveFile(fileName: name, bytes: bytes, mimeType: mime);
  }
}
