import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'ai_service.dart';

class OpenAiGenerator implements AiGenerator {
  final String apiKey;
  final String baseUrl;
  final String model;

  OpenAiGenerator({
    required this.apiKey,
    this.baseUrl = 'https://api.openai.com/v1',
    this.model = 'gpt-image-1',
  });

  @override
  Future<Uint8List> generate(GenerationRequest request) async {
    if (apiKey.isEmpty) {
      throw StateError('OPENAI_API_KEY manquant. Lancez avec --dart-define=OPENAI_API_KEY=...');
    }

    if (request.seedImageBytes != null && request.seedImageBytes!.isNotEmpty) {
      return _editWithImage(request);
    } else if ((request.prompt ?? '').isNotEmpty) {
      return _generateFromText(request.prompt!.trim());
    } else {
      throw ArgumentError('Prompt ou image requis');
    }
  }

  Future<Uint8List> _generateFromText(String prompt) async {
    final uri = Uri.parse('$baseUrl/images/generations');
    final resp = await http.post(
      uri,
      headers: {
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'model': model,
        'prompt': prompt,
        'size': '1024x1024',
        'n': 1,
        'response_format': 'b64_json',
      }),
    );
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final list = data['data'] as List<dynamic>;
      final b64 = list.first['b64_json'] as String;
      return base64Decode(b64);
    }
    throw StateError('OpenAI error ${resp.statusCode}: ${resp.body}');
  }

  Future<Uint8List> _editWithImage(GenerationRequest req) async {
    final uri = Uri.parse('$baseUrl/images/edits');
    final request = http.MultipartRequest('POST', uri);
    request.headers['Authorization'] = 'Bearer $apiKey';
    request.fields['model'] = model;
    if ((req.prompt ?? '').isNotEmpty) request.fields['prompt'] = req.prompt!.trim();
    request.fields['size'] = '1024x1024';
    request.fields['n'] = '1';
    request.fields['response_format'] = 'b64_json';

    request.files.add(http.MultipartFile.fromBytes(
      'image',
      req.seedImageBytes!,
      filename: 'seed.png',
    ));

    final streamed = await request.send();
    final resp = await http.Response.fromStream(streamed);

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final list = data['data'] as List<dynamic>;
      final b64 = list.first['b64_json'] as String;
      return base64Decode(b64);
    }
    throw StateError('OpenAI edit error ${resp.statusCode}: ${resp.body}');
  }
}
