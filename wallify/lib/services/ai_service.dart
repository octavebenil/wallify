import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'gemini_generator.dart';
import 'openai_generator.dart';

class GenerationRequest {
  final String? prompt;
  final Uint8List? seedImageBytes;
  final String? seedImageMimeType;

  const GenerationRequest({this.prompt, this.seedImageBytes, this.seedImageMimeType});
}

abstract class AiGenerator {
  Future<Uint8List> generate(GenerationRequest request);
}

class MockAiGenerator implements AiGenerator {
  @override
  Future<Uint8List> generate(GenerationRequest request) async {
    if (request.seedImageBytes != null && request.seedImageBytes!.isNotEmpty) {
      return request.seedImageBytes!;
    }
    final String text = request.prompt?.trim().isNotEmpty == true
        ? request.prompt!.trim()
        : 'Wallify';
    return _generateGradientWallpaper(1440, 3200, text);
  }

  Future<Uint8List> _generateGradientWallpaper(int width, int height, String seed) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    final colors = _colorsFromSeed(seed);
    final paint = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 0),
        Offset(width.toDouble(), height.toDouble()),
        [colors[0], colors[1]],
      );
    canvas.drawRect(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), paint);

    final tp = TextPainter(
      text: TextSpan(
        text: 'WALLIFY',
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.08),
          fontSize: width * 0.2,
          fontWeight: FontWeight.w900,
          letterSpacing: 4,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: width.toDouble());

    tp.paint(canvas, Offset((width - tp.width) / 2, (height - tp.height) / 2));

    final picture = recorder.endRecording();
    final img = await picture.toImage(width, height);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }

  List<Color> _colorsFromSeed(String seed) {
    int hash = 0;
    for (int i = 0; i < seed.length; i++) {
      hash = seed.codeUnitAt(i) + ((hash << 5) - hash);
    }
    final rnd = Random(hash);
    final h1 = rnd.nextDouble() * 360;
    final h2 = (h1 + 60 + rnd.nextDouble() * 120) % 360;
    final c1 = HSLColor.fromAHSL(1, h1, 0.6, 0.5).toColor();
    final c2 = HSLColor.fromAHSL(1, h2, 0.7, 0.6).toColor();
    return [c1, c2];
  }
}

const String _aiProvider = String.fromEnvironment('AI_PROVIDER', defaultValue: 'mock');
const String _openaiKey = String.fromEnvironment('OPENAI_API_KEY');
const String _openaiModel = String.fromEnvironment('OPENAI_MODEL', defaultValue: 'gpt-image-1');
const String _openaiBase = String.fromEnvironment('OPENAI_BASE_URL', defaultValue: 'https://api.openai.com/v1');

const String _geminiKey = String.fromEnvironment('GEMINI_API_KEY');
const String _geminiModel = String.fromEnvironment('GEMINI_MODEL', defaultValue: 'gemini-2.5-flash-image');
const String _geminiBase = String.fromEnvironment('GEMINI_BASE_URL', defaultValue: 'https://generativelanguage.googleapis.com/v1beta/models');

final aiGeneratorProvider = Provider<AiGenerator>((ref) {
  switch (_aiProvider.toLowerCase()) {
    case 'openai':
      return OpenAiGenerator(apiKey: _openaiKey, baseUrl: _openaiBase, model: _openaiModel);
    case 'gemini':
      return GeminiGenerator(apiKey: _geminiKey, model: _geminiModel, baseUrl: _geminiBase);
    default:
      return MockAiGenerator();
  }
});
