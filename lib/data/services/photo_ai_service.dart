import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/meal_analysis.dart';
import '../models/photo_ai_usage.dart';
import 'auth_service.dart';
import 'photo_ai_failure.dart';
import 'connection_failures.dart';
export 'photo_ai_failure.dart';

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
  final Future<dynamic> Function()? _usageLoader;
  PhotoAiService(
      this._client, {
        AuthService? auth,
        MealCompressor? compressor,
        MealInvoker? invoke,
        Future<dynamic> Function()? usageLoader,
      }) : _auth = auth ?? AuthService(_client),
        _compressor = compressor,
        _invoke = invoke,
        _usageLoader = usageLoader;

  Future<PhotoAiUsage> getUsage() async {
    final owner = _auth.currentAccount?.id;
    if (owner == null) throw const PhotoAiFailure('login_required');
    try {
      final value =
      await (_usageLoader?.call() ?? _client.rpc('get_photo_ai_usage'))
          .timeout(const Duration(seconds: 10));
      if (_auth.currentAccount?.id != owner)
        throw const PhotoAiFailure('session_changed');
      if (value is! Map) throw const FormatException('Invalid usage');
      return PhotoAiUsage.fromJson(Map<String, dynamic>.from(value));
    } on PhotoAiFailure {
      rethrow;
    } on PostgrestException catch (error) {
      throw PhotoAiFailure(
        ['PGRST202', '42883', '42P01'].contains(error.code)
            ? 'not_configured'
            : 'usage_unavailable',
        reference:
        [
          'PGRST202',
          '42883',
          '42P01',
          '42501',
          'PGRST301',
        ].contains(error.code)
            ? error.code
            : 'usage_request_failed',
      );
    } catch (error) {
      throw PhotoAiFailure(transportFailureCode(error) ?? 'usage_unavailable');
    }
  }

  Future<void> checkConnection() async {
    final owner = _auth.currentAccount?.id, token = _auth.accessToken;
    if (owner == null || token == null)
      throw const PhotoAiFailure('login_required');
    try {
      final response = await _client.functions
          .invoke(
        'analyze-food',
        method: HttpMethod.get,
        headers: {'Authorization': 'Bearer $token'},
      )
          .timeout(const Duration(seconds: 15));
      if (_auth.currentAccount?.id != owner)
        throw const PhotoAiFailure('session_changed');
      if (response.status != 200)
        throw PhotoAiFailure.http(response.status, response.data);
      if (response.data is! Map ||
          response.data['functionVersion'] != 'nutritrack-photo-v12') {
        throw const PhotoAiFailure(
          'deployment_outdated',
          reference: 'health_version_mismatch',
        );
      }
      // Read-only allowance check: no image, reservation or Gemini request.
      await getUsage();
    } on PhotoAiFailure {
      rethrow;
    } on FunctionException catch (error) {
      throw PhotoAiFailure.http(error.status, error.details);
    } catch (error) {
      throw PhotoAiFailure(transportFailureCode(error) ?? 'client_error');
    }
  }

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
    final Uint8List? compressed;
    try {
      compressed =
      await (_compressor?.call(imageFile) ??
          FlutterImageCompress.compressWithFile(
            imageFile.absolute.path,
            minWidth: 1280,
            minHeight: 1280,
            quality: 78,
            format: CompressFormat.jpeg,
          ))
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw const PhotoAiFailure(
        'image_processing_failed',
        reference: 'image_processing',
      );
    }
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
      if (response.status != 200)
        throw PhotoAiFailure.http(response.status, response.data);
      if (response.data is! Map)
        throw const PhotoAiFailure(
          'invalid_result',
          reference: 'HTTP 200 · unexpected_format',
        );
      return MealAnalysis.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on PhotoAiFailure {
      rethrow;
    } on FunctionException catch (error) {
      throw PhotoAiFailure.http(error.status, error.details);
    } on FormatException {
      throw const PhotoAiFailure('invalid_result');
    } on TypeError {
      throw const PhotoAiFailure('invalid_result');
    } catch (error) {
      throw PhotoAiFailure(transportFailureCode(error) ?? 'client_error');
    }
  }
}
