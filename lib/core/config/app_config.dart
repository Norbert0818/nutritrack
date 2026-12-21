import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Public mobile settings only. Provider secrets belong on the server.
/// One asset supplies startup, Auth and the connection check.
class AppConfig {
  static String? get emailConfirmationRedirect => externalMealBaseUrl.isEmpty
      ? null
      : Uri.parse(
    externalMealBaseUrl,
  ).replace(path: '/auth-confirmed').toString();
  static const assetPath = 'assets/config/app.env';
  static Map<String, String> _values = const {};

  static String get supabaseUrl => _values['SUPABASE_URL'] ?? '';
  static String get supabasePublishableKey =>
      _values['SUPABASE_PUBLISHABLE_KEY'] ?? '';
  static String get externalMealBaseUrl =>
      _values['EXTERNAL_MEAL_BASE_URL'] ?? '';

  static Future<void> load() async {
    final env = DotEnv();
    try {
      await env.load(fileName: assetPath);
    } catch (_) {
      throw const AppConfigurationException('asset_unavailable');
    }
    final next = <String, String>{
      for (final name in [
        'SUPABASE_URL',
        'SUPABASE_PUBLISHABLE_KEY',
        'EXTERNAL_MEAL_BASE_URL',
      ])
        name: (env.env[name] ?? '').trim(),
    };
    final urlText = next['SUPABASE_URL']!;
    if (urlText.isEmpty) {
      throw const AppConfigurationException('missing_supabase_url');
    }
    final url = Uri.tryParse(urlText);
    if (url == null ||
        url.scheme != 'https' ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty ||
        url.hasQuery ||
        url.hasFragment ||
        !['', '/'].contains(url.path) ||
        urlText.contains('\\')) {
      throw const AppConfigurationException('invalid_supabase_url');
    }
    final key = next['SUPABASE_PUBLISHABLE_KEY']!;
    if (key.isEmpty) {
      throw const AppConfigurationException('missing_publishable_key');
    }
    if (!_isPublicKey(key)) {
      throw const AppConfigurationException('invalid_publishable_key');
    }
    next['SUPABASE_URL'] = urlText.replaceFirst(RegExp(r'/+$'), '');
    // Keep a validated snapshot; loading another dotenv cannot change it later.
    _values = Map.unmodifiable(next);
  }

  static bool _isPublicKey(String key) {
    if (RegExp(r'^sb_publishable_[A-Za-z0-9_-]{20,}$').hasMatch(key)) {
      return true;
    }
    // Legacy anon keys remain usable; service_role must not be bundled.
    // This guards the key type, not its signature or server authentication.
    final parts = key.split('.');
    if (parts.length != 3 || !key.startsWith('eyJ')) return false;
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      return payload is Map && payload['role'] == 'anon';
    } catch (_) {
      return false;
    }
  }
}

class AppConfigurationException implements Exception {
  final String code;
  const AppConfigurationException(this.code);
  @override
  String toString() => 'AppConfigurationException: $code';
}
