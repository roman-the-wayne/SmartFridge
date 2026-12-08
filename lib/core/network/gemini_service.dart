import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

class GeminiService {
  final String apiKey;

  GeminiService({String? apiKey})
      : apiKey = apiKey ?? const String.fromEnvironment('GEMINI_API_KEY', defaultValue: '');

  Future<List<Map<String, dynamic>>> analyzeFridgeImage(String imagePath) async {
    final keyToUse = apiKey.isNotEmpty ? apiKey : 'YOUR_GEMINI_API_KEY';

    if (keyToUse == 'YOUR_GEMINI_API_KEY' || keyToUse.isEmpty) {
      debugPrint('Warning: Gemini API Key is missing. Returning mock recognition data.');
      return _getMockDetectedItems();
    }

    try {
      final model = GenerativeModel(
        model: 'gemini-1.5-flash',
        apiKey: keyToUse,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          temperature: 0.2,
        ),
      );

      final imageBytes = await File(imagePath).readAsBytes();
      final prompt = Content.multi([
        TextPart('''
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
'''),
        DataPart('image/jpeg', imageBytes),
      ]);

      final response = await model.generateContent([prompt]);
      final text = response.text;
      if (text == null || text.trim().isEmpty) {
        throw Exception('Пустой ответ от Gemini API');
      }

      // Cleanup markdown if present
      String cleanJson = text.trim();
      if (cleanJson.startsWith('```json')) {
        cleanJson = cleanJson.substring(7);
      }
      if (cleanJson.startsWith('```')) {
        cleanJson = cleanJson.substring(3);
      }
      if (cleanJson.endsWith('```')) {
        cleanJson = cleanJson.substring(0, cleanJson.length - 3);
      }
      cleanJson = cleanJson.trim();

      final Map<String, dynamic> parsed = jsonDecode(cleanJson);
      final List<dynamic> itemsList = parsed['items'] ?? [];

      return itemsList.cast<Map<String, dynamic>>();
    } catch (e, stack) {
      debugPrint('Gemini API Error: $e\n$stack');
      rethrow;
    }
  }

  List<Map<String, dynamic>> _getMockDetectedItems() {
    return [
      {
        'raw_name': 'Молоко',
        'quantity': 1.0,
        'unit': 'л',
        'confidence': 0.95,
      },
      {
        'raw_name': 'Яйца',
        'quantity': 3.0,
        'unit': 'шт',
        'confidence': 0.90,
      },
      {
        'raw_name': 'Сыр',
        'quantity': 1.0,
        'unit': 'уп',
        'confidence': 0.85,
      },
      {
        'raw_name': 'Яблоки',
        'quantity': 4.0,
        'unit': 'шт',
        'confidence': 0.88,
      },
    ];
  }
}
