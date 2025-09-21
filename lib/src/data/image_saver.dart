import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

class ImageSaverResult {
  ImageSaverResult({required this.success, this.filePath, this.error});
  final bool success;
  final String? filePath;
  final Object? error;
}

class ImageSaver {
  static Future<ImageSaverResult> savePng(Uint8List bytes) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final file = File('${dir.path}${Platform.pathSeparator}aurora_$timestamp.png');
      await file.writeAsBytes(bytes);
      return ImageSaverResult(success: true, filePath: file.path);
    } catch (e) {
      return ImageSaverResult(success: false, error: e);
    }
  }
}
