import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/meal_analysis.dart';
import 'auth_service.dart';

class PhotoAiFailure implements Exception {
  final String code;
  const PhotoAiFailure(this.code);
}

typedef MealCompressor = Future<Uint8List?> Function(File image);
typedef MealInvoker =
Future<FunctionResponse> Function(
    Map<String, dynamic> body,
    Map<String, String> headers,
    );

class PhotoAiService {
  final SupabaseClient _client;
  final AuthService _auth;
  final MealCompressor? _compressor;
  final MealInvoker? _invoke;
  PhotoAiService(
      this._client, {
        AuthService? auth,
        MealCompressor? compressor,
        MealInvoker? invoke,
      }) : _auth = auth ?? AuthService(_client),
        _compressor = compressor,
        _invoke = invoke;

  Future<MealAnalysis> analyzeMeal({
    required File imageFile,
    required String plateSize,
    required String lang,
    String userHint = '',
  }) async {
    final owner = _auth.currentAccount?.id;
    if (owner == null) throw const PhotoAiFailure('login_required');
    if (!['small', 'medium', 'large'].contains(plateSize) ||
        !['hu', 'ro', 'en'].contains(lang) ||
        userHint.length > 1000) {
      throw const PhotoAiFailure('invalid_request');
    }
    final compressed =
    await (_compressor?.call(imageFile) ??
        FlutterImageCompress.compressWithFile(
          imageFile.absolute.path,
          minWidth: 1280,
          minHeight: 1280,
          quality: 78,
          format: CompressFormat.jpeg,
        ));
    if (compressed == null || compressed.isEmpty || compressed.length > 3000000)
      throw const PhotoAiFailure('invalid_image');
    if (_auth.currentAccount?.id != owner)
      throw const PhotoAiFailure('session_changed');
    final token = _auth.accessToken;
    if (token == null || token.isEmpty)
      throw const PhotoAiFailure('login_required');
    final body = {
      'imageBase64': base64Encode(compressed),
      'mimeType': 'image/jpeg',
      'plateSize': plateSize,
      'userHint': userHint.trim(),
      'lang': lang,
    };
    try {
      final headers = {'Authorization': 'Bearer $token'};
      final response =
      await (_invoke?.call(body, headers) ??
          _client.functions.invoke(
            'analyze-food',
            body: body,
            headers: headers,
          ))
          .timeout(const Duration(seconds: 60));
      if (_auth.currentAccount?.id != owner)
        throw const PhotoAiFailure('session_changed');
      if (response.status != 200 || response.data is! Map)
        throw PhotoAiFailure(_errorCode(response.status, response.data));
      return MealAnalysis.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on PhotoAiFailure {
      rethrow;
    } on FunctionException catch (error) {
      throw PhotoAiFailure(_errorCode(error.status, error.details));
    } on FormatException {
      throw const PhotoAiFailure('invalid_result');
    } catch (_) {
      throw const PhotoAiFailure('connection_failed');
    }
  }

  String _errorCode(int status, dynamic data) {
    if (status == 401 || status == 403) return 'login_required';
    if (status == 429) return 'rate_limit';
    if (data is Map &&
        ['not_configured', 'no_food', 'invalid_image'].contains(data['error']))
      return data['error'] as String;
    return status == 404 ? 'not_configured' : 'analysis_failed';
  }
}
