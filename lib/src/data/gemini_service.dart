import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

/// Service that calls the deployed Cloud Function to convert an image to line-art.
/// If the call fails for any reason, returns the original [imageBytes] so the UI stays responsive.
class GeminiService {
  // Cloud Function endpoint can be overridden via .env
  static String get _endpoint =>
      (dotenv.env['CREATE_ROUGH_URL']?.trim().isNotEmpty == true)
          ? dotenv.env['CREATE_ROUGH_URL']!.trim()
          : (dotenv.env['IMAGE2LINEART_URL']?.trim().isNotEmpty == true)
              ? dotenv.env['IMAGE2LINEART_URL']!.trim()
              : 'https://us-central1-auroradrawer.cloudfunctions.net/create_rough';

  /// Sends the selected image to the Cloud Function and expects a base64 image in response.
  /// [prompt] is currently unused server-side but kept for API compatibility.
  /// On error, returns [imageBytes].
  static Future<Uint8List> imageToLineart({
    required Uint8List imageBytes,
    required String prompt,
    String mimeType = 'image/png',
  }) async {
    try {
      final b64 = base64Encode(imageBytes);
      final resp = await http.post(
        Uri.parse(_endpoint),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'imageBase64': b64,
          'mimeType': mimeType,
          // Keep prompt in case backend later uses it
          'prompt': prompt,
        }),
      );

      if (resp.statusCode != 200) {
        print('[GeminiService] HTTP ${resp.statusCode}: ${resp.body}');
        return imageBytes;
      }

      final Map<String, dynamic> json = jsonDecode(resp.body) as Map<String, dynamic>;
      final String? outB64 = json['imageBase64'] as String?;
      if (outB64 == null || outB64.isEmpty) {
        print('[GeminiService] No imageBase64 in response.');
        return imageBytes;
      }
      final bytes = base64Decode(outB64);
      return Uint8List.fromList(bytes);
    } catch (e) {
      print('[GeminiService] Calling Cloud Function failed: $e');
      return imageBytes;
    }
  }
}
