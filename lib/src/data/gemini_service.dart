import 'dart:typed_data';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

/// Gemini requests implemented via google_generative_ai SDK (API key).
/// If GEMINI_API_KEY is not set, this service returns the input image bytes
/// so the UI can continue to function without errors.
class GeminiService {
  static String get _apiKey => dotenv.env['GEMINI_API_KEY']?.trim() ?? '';

  static String get _modelName {
    final gModel = dotenv.env['GEMINI_MODEL']?.trim();
    if (gModel != null && gModel.isNotEmpty) return gModel;
    return 'gemini-1.5-flash';
  }

  /// Sends the selected image with a textual prompt to Gemini and expects an image-like output.
  /// On error or when not configured, returns [imageBytes].
  static Future<Uint8List> imageToLineart({
    required Uint8List imageBytes,
    required String prompt,
    String mimeType = 'image/png',
  }) async {
    if (_apiKey.isEmpty) {
      print('[GeminiService] GEMINI_API_KEY is not set. Returning the original image.');
      return imageBytes;
    }

    try {
      final model = GenerativeModel(
        model: _modelName,
        apiKey: _apiKey,
        generationConfig: GenerationConfig(
          responseMimeType: 'image/png',
        ),
      );
      final request = [
        Content.multi([
          TextPart(prompt),
          DataPart(mimeType, imageBytes),
        ]),
      ];

      final response = await model.generateContent(request);
      // Try to find binary (image) data parts in candidates
      final candidates = response.candidates;
      if (candidates != null) {
        for (final cand in candidates) {
          final parts = cand.content.parts;
          for (final part in parts) {
            if (part is DataPart) {
              final bytes = part.bytes; // DataPart exposes `bytes` in google_generative_ai 0.4.x
              if (bytes.isNotEmpty) {
                return Uint8List.fromList(bytes);
              }
            }
          }
        }
      }

      // If no binary found, as a fallback return original image
      print('[GeminiService] No binary output found in response; returning original image.');
      return imageBytes;
    } catch (e) {
      print('[GeminiService] SDK call failed: $e');
      return imageBytes;
    }
  }
}
