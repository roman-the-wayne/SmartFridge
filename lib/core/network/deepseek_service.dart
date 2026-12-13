import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

class DeepSeekService {
  static const String defaultBaseUrl = 'https://api.deepseek.com';
  static const String defaultModel = 'deepseek-flash';

  final String apiKey;
  final String baseUrl;
  final String model;

  DeepSeekService({
    String? apiKey,
    this.baseUrl = defaultBaseUrl,
    this.model = defaultModel,
  }) : apiKey =
           apiKey ??
           const String.fromEnvironment('DEEPSEEK_API_KEY', defaultValue: '');

  Future<List<Map<String, dynamic>>> analyzeFridgeImage(
    String imagePath,
  ) async {
    final effectiveApiKey = await _getEffectiveApiKey();

    if (effectiveApiKey.isEmpty) {
      debugPrint(
        'Warning: DeepSeek API Key is missing. Returning mock recognition data.',
      );
      return _getMockDetectedItems();
    }

    try {
      final imageBytes = await File(imagePath).readAsBytes();
      final imageDataUrl =
          'data:${_mimeTypeFor(imagePath)};base64,${base64Encode(imageBytes)}';

      final response = await http
          .post(
            Uri.parse('${_normalizedBaseUrl()}/chat/completions'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $effectiveApiKey',
            },
            body: jsonEncode({
              'model': model,
              'messages': [
                {'role': 'system', 'content': _systemPrompt},
                {
                  'role': 'user',
                  'content': [
                    {
                      'type': 'text',
                      'text': 'Распознай продукты на этом фото холодильника.',
                    },
                    {
                      'type': 'image_url',
                      'image_url': {'url': imageDataUrl},
                    },
                  ],
                },
              ],
              'temperature': 0.2,
              'max_tokens': 4096,
              'thinking': {'type': 'disabled'},
              'response_format': {'type': 'json_object'},
              'stream': false,
            }),
          )
          .timeout(const Duration(seconds: 90));

      if (response.statusCode != 200) {
        throw Exception(
          'DeepSeek API вернул код ${response.statusCode}: ${_decodeError(response.body)}',
        );
      }

      final String rawBody = utf8.decode(response.bodyBytes);
      final Map<String, dynamic> body =
          jsonDecode(rawBody) as Map<String, dynamic>;
      final choices = body['choices'];
      if (choices is! List || choices.isEmpty) {
        throw Exception(
          'DeepSeek API вернул ответ без choices: ${_shorten(rawBody)}',
        );
      }

      final choice = choices.first as Map<String, dynamic>;
      final message = choice['message'];
      final content = message is Map ? message['content'] : null;
      if (content is! String || content.trim().isEmpty) {
        final finishReason = choice['finish_reason'];
        final reasoning = message is Map ? message['reasoning_content'] : null;
        throw Exception(
          'Пустой ответ от DeepSeek API '
          '(finish_reason: $finishReason, '
          'reasoning_content: ${reasoning == null ? 'нет' : 'есть'}): '
          '${_shorten(rawBody)}',
        );
      }

      final Map<String, dynamic> parsed =
          jsonDecode(_extractJson(content)) as Map<String, dynamic>;
      final List<dynamic> itemsList = parsed['items'] ?? const [];

      return itemsList
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (e, stack) {
      debugPrint('DeepSeek API Error: $e\n$stack');
      rethrow;
    }
  }

  String _shorten(String text) {
    final singleLine = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return singleLine.length > 600
        ? '${singleLine.substring(0, 600)}...'
        : singleLine;
  }

  Future<String> _getEffectiveApiKey() async {
    if (apiKey.isNotEmpty) {
      return apiKey;
    }

    // 1. Проверка ключа, переданного через --dart-define=DEEPSEEK_API_KEY=...
    const envDefineKey =
        String.fromEnvironment('DEEPSEEK_API_KEY', defaultValue: '');
    if (envDefineKey.isNotEmpty) {
      return envDefineKey;
    }

    // 2. Из локального файла assets/env или .env (Desktop / Local)
    for (final path in ['assets/env', '.env']) {
      try {
        final file = File(path);
        if (await file.exists()) {
          final lines = await file.readAsLines();
          final key = _parseEnvKey(lines);
          if (key.isNotEmpty) return key;
        }
      } catch (_) {}
    }

    // 3. Из ассетов Flutter (assets/env или .env на эмуляторе/телефоне)
    for (final assetPath in ['assets/env', '.env']) {
      try {
        final content = await rootBundle.loadString(assetPath);
        final lines = content.split('\n');
        final key = _parseEnvKey(lines);
        if (key.isNotEmpty) return key;
      } catch (_) {}
    }

    return '';
  }



  String _parseEnvKey(List<String> lines) {
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.startsWith('DEEPSEEK_API_KEY=')) {
        var key = trimmed.substring('DEEPSEEK_API_KEY='.length).trim();
        if ((key.startsWith('"') && key.endsWith('"')) ||
            (key.startsWith("'") && key.endsWith("'"))) {
          key = key.substring(1, key.length - 1);
        }
        if (key.isNotEmpty && key != 'sk-your-key-here') {
          return key;
        }
      }
    }
    return '';
  }


  String _normalizedBaseUrl() {
    final url = baseUrl.trim();
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  String _mimeTypeFor(String imagePath) {
    final lower = imagePath.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.heic')) return 'image/heic';
    return 'image/jpeg';
  }

  String _extractJson(String raw) {
    var text = raw.trim();
    if (text.startsWith('```json')) {
      text = text.substring(7);
    } else if (text.startsWith('```')) {
      text = text.substring(3);
    }
    if (text.endsWith('```')) {
      text = text.substring(0, text.length - 3);
    }
    text = text.trim();

    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start != -1 && end > start) {
      text = text.substring(start, end + 1);
    }
    return text;
  }

  String _decodeError(String rawBody) {
    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map) {
        final error = decoded['error'];
        if (error is Map && error['message'] is String) {
          return error['message'] as String;
        }
        if (decoded['message'] is String) {
          return decoded['message'] as String;
        }
      }
    } catch (_) {}
    return rawBody.length > 500 ? rawBody.substring(0, 500) : rawBody;
  }

  List<Map<String, dynamic>> _getMockDetectedItems() {
    return [
      {'raw_name': 'Молоко', 'quantity': 1.0, 'unit': 'л', 'confidence': 0.95},
      {'raw_name': 'Яйца', 'quantity': 3.0, 'unit': 'шт', 'confidence': 0.90},
      {'raw_name': 'Сыр', 'quantity': 1.0, 'unit': 'уп', 'confidence': 0.85},
      {'raw_name': 'Яблоки', 'quantity': 4.0, 'unit': 'шт', 'confidence': 0.88},
    ];
  }

  static const String _systemPrompt = '''
Ты — AI-ассистент умного холодильника.
Проанализируй фото открытого холодильника и перечисли все распознанные продукты питания и напитки.
Верни результат ИСКЛЮЧИТЕЛЬНО в формате JSON следующей структуры:
{
  "items": [
    {
      "raw_name": "Молоко 2.5%",
      "quantity": 1.0,
      "unit": "л",
      "confidence": 0.95
    },
    {
      "raw_name": "Яйца",
      "quantity": 10.0,
      "unit": "шт",
      "confidence": 0.9
    }
  ]
}
Используй русские названия и общепринятые единицы измерения (шт, л, г, кг, уп). Не добавляй разметку markdown.
''';
}
