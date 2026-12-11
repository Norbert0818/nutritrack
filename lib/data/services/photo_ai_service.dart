import 'dart:convert';
import 'dart:io';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class PhotoAiService {
  final SupabaseClient _supabase;
  PhotoAiService(this._supabase);

  // Optional: you can also paste your AI Studio key here, or enter it inside the Photo AI screen
  static const String defaultGeminiApiKey = '';

  String get _effectiveApiKey {
    final stored =
        (Hive.box('nutritrack_cache').get('gemini_api_key') as String?)?.trim() ??
            '';
    return stored.isNotEmpty ? stored : defaultGeminiApiKey;
  }

  Future analyzeMeal({
    required File imageFile,
    required String plateSize, // 'small', 'medium', 'large'
    required String lang,      // 'hu', 'en', 'ro'
    String userHint = '',
  }) async {
    final compressed = await FlutterImageCompress.compressWithFile(
      imageFile.absolute.path,
      minWidth: 800,
      minHeight: 800,
      quality: 75,
      format: CompressFormat.jpeg,
    );

    if (compressed == null) {
      throw Exception('Image compression failed');
    }

    final base64Image = base64Encode(compressed);
    final apiKey = _effectiveApiKey;

    // 1. Try Supabase Edge Function first if user is signed in
    if (_supabase.auth.currentUser != null) {
      try {
        final response = await _supabase.functions.invoke(
          'analyze-food',
          body: {
            'imageBase64': base64Image,
            'mimeType': 'image/jpeg',
            'plateSize': plateSize,
            'userHint': userHint,
            'lang': lang,
          },
        );
        if (response.status == 200 && response.data != null) {
          return Map<String, dynamic>.from(response.data as Map);
        }
      } catch (_) {
        // Fall through to direct Gemini API if key is available
        if (apiKey.isEmpty) rethrow;
      }
    }

    // 2. Direct Gemini 3.5 Flash-Lite call (works in Guest mode or before Edge Function deploy)
    if (apiKey.isEmpty) {
      throw Exception(
        'Sign in (with deployed Edge Function) OR tap the Key icon in the top-right to add a Gemini API key.',
      );
    }

    return _callGeminiDirect(
      apiKey: apiKey,
      base64Image: base64Image,
      plateSize: plateSize,
      userHint: userHint,
      lang: lang,
    );
  }

  Future _callGeminiDirect({
    required String apiKey,
    required String base64Image,
    required String plateSize,
    required String userHint,
    required String lang,
  }) async {
    final langName =
    lang == 'ro' ? 'Romanian' : (lang == 'en' ? 'English' : 'Hungarian');

    final prompt = '''
Analyze this meal photo and estimate calories and macronutrients accurately.
Respond in $langName.
Context:
- Plate/portion size: $plateSize
- User note: ${userHint.isEmpty ? 'None' : userHint}

Rules:
- Break down every visible component with realistic cooked/served gram estimates.
- Account for likely cooking oil/sauce if visible or typical.
- Keep item names concise.
''';

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent?key=$apiKey',
    );

    final resp = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': prompt},
              {
                'inlineData': {
                  'mimeType': 'image/jpeg',
                  'data': base64Image,
                },
              },
            ],
          },
        ],
        'generationConfig': {
          'temperature': 0.2,
          'responseMimeType': 'application/json',
          'responseSchema': {
            'type': 'OBJECT',
            'properties': {
              'meal_title': {'type': 'STRING'},
              'confidence': {
                'type': 'STRING',
                'enum': ['high', 'medium', 'low'],
              },
              'total_calories': {'type': 'INTEGER'},
              'total_protein': {'type': 'NUMBER'},
              'total_carbs': {'type': 'NUMBER'},
              'total_fat': {'type': 'NUMBER'},
              'items': {
                'type': 'ARRAY',
                'items': {
                  'type': 'OBJECT',
                  'properties': {
                    'name': {'type': 'STRING'},
                    'grams': {'type': 'INTEGER'},
                    'calories': {'type': 'INTEGER'},
                    'protein': {'type': 'NUMBER'},
                    'carbs': {'type': 'NUMBER'},
                    'fat': {'type': 'NUMBER'},
                  },
                  'required': [
                    'name',
                    'grams',
                    'calories',
                    'protein',
                    'carbs',
                    'fat',
                  ],
                },
              },
            },
            'required': [
              'meal_title',
              'confidence',
              'total_calories',
              'total_protein',
              'total_carbs',
              'total_fat',
              'items',
            ],
          },
        },
      }),
    );

    if (resp.statusCode != 200) {
      throw Exception('Gemini API error (${resp.statusCode}): ${resp.body}');
    }

    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final rawText =
    decoded['candidates']?[0]?['content']?['parts']?[0]?['text'] as String?;
    if (rawText == null || rawText.isEmpty) {
      throw Exception('Empty response from Gemini');
    }

    return Map<String, dynamic>.from(jsonDecode(rawText) as Map);
  }
}