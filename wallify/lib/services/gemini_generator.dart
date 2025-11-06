import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'ai_service.dart';

class GeminiGenerator implements AiGenerator {
  final String apiKey;
  final String model;
  final String baseUrl;

  GeminiGenerator({
    required this.apiKey,
    this.model = 'gemini-2.5-flash-image',
    this.baseUrl = 'https://generativelanguage.googleapis.com/v1beta/models',
  });

  @override
  Future<Uint8List> generate(GenerationRequest request) async {
    if (apiKey.isEmpty) {
      throw StateError('GEMINI_API_KEY manquant. Lancez avec --dart-define=GEMINI_API_KEY=...');
    }

    final uri = Uri.parse('$baseUrl/$model:generateContent');
    final parts = <Map<String, dynamic>>[];
    if ((request.prompt ?? '').isNotEmpty) {
      parts.add({'text': request.prompt!.trim()});
    }
    if (request.seedImageBytes != null && request.seedImageBytes!.isNotEmpty) {
      parts.add({
        'inline_data': {
          'mime_type': request.seedImageMimeType ?? 'image/png',
          'data': base64Encode(request.seedImageBytes!),
        }
      });
    }
    if (parts.isEmpty) {
      throw ArgumentError('Prompt ou image requis');
    }

    final resp = await http
        .post(
          uri,
          headers: {
            'x-goog-api-key': apiKey,
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'contents': [
              {
                'parts': parts,
              }
            ],
          }),
        )
        .timeout(const Duration(seconds: 60));

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw StateError('Gemini error ${resp.statusCode}: ${resp.body}');
    }

    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final candidates = (data['candidates'] as List?) ?? const [];
    for (final c in candidates) {
      final content = (c['content'] as Map<String, dynamic>?);
      final partsResp = (content?['parts'] as List?) ?? const [];
      for (final p in partsResp) {
        final m = p as Map<String, dynamic>;
        // REST may return inline_data; some clients surface inlineData
        if (m['inline_data'] is Map) {
          final inline = m['inline_data'] as Map<String, dynamic>;
          final b64 = inline['data'];
          if (b64 is String && b64.isNotEmpty) {
            return base64Decode(b64);
          }
        }
        if (m['inlineData'] is Map) {
          final inline = m['inlineData'] as Map<String, dynamic>;
          final b64 = inline['data'];
          if (b64 is String && b64.isNotEmpty) {
            return base64Decode(b64);
          }
        }
      }
    }

    throw StateError('Réponse Gemini sans image');
  }
}
