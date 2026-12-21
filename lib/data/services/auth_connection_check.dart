import 'dart:convert';
import 'package:http/http.dart' as http;
import 'connection_failures.dart';

class AuthConnectionReport {
  final String code;
  final String? reference;
  const AuthConnectionReport(this.code, {this.reference});
}

class AuthConnectionChecker {
  final String projectUrl, publicKey;
  final http.Client transport;
  AuthConnectionChecker({
    required this.projectUrl,
    required this.publicKey,
    http.Client? transport,
  }) : transport = transport ?? http.Client();
  String get hostLabel => Uri.tryParse(projectUrl.trim())?.host ?? 'invalid';
  String get keyLabel {
    final key = publicKey.trim();
    if (key.isEmpty) return 'missing';
    final kind = key.startsWith('sb_publishable_')
        ? 'publishable'
        : key.startsWith('eyJ')
        ? 'legacy'
        : 'invalid';
    return '$kind · ${key.length} · …${key.length < 6 ? 'invalid' : key.substring(key.length - 6)}';
  }

  Future<AuthConnectionReport> check() async {
    final uri = Uri.tryParse(projectUrl);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        publicKey.trim().isEmpty ||
        publicKey.startsWith('sb_secret_') ||
        !['', '/'].contains(uri.path))
      return const AuthConnectionReport(
        'configuration_error',
        reference: 'local_config',
      );
    try {
      // Public, read-only endpoint. Never send email/password or create a user.
      final response = await transport
          .get(
        uri.replace(
          path:
          '${uri.path.replaceAll(RegExp(r'/$'), '')}/auth/v1/settings',
        ),
        headers: {'apikey': publicKey},
      )
          .timeout(const Duration(seconds: 10));
      final reference = 'HTTP ${response.statusCode}';
      if (response.statusCode == 401 || response.statusCode == 403)
        return AuthConnectionReport(
          'configuration_error',
          reference: reference,
        );
      if (response.statusCode >= 500)
        return AuthConnectionReport('server_error', reference: reference);
      if (response.statusCode != 200)
        return AuthConnectionReport('connection_failed', reference: reference);
      final data = jsonDecode(response.body);
      if (data is! Map || data['external'] is! Map)
        return AuthConnectionReport(
          'unexpected_response',
          reference: reference,
        );
      if (data['disable_signup'] == true || data['external']['email'] != true)
        return AuthConnectionReport('signup_disabled', reference: reference);
      return AuthConnectionReport('connection_ok', reference: reference);
    } on FormatException {
      return const AuthConnectionReport(
        'unexpected_response',
        reference: 'HTTP 200',
      );
    } catch (error) {
      final code = transportFailureCode(error) ?? 'client_error';
      return AuthConnectionReport(code, reference: code);
    }
  }

  void close() => transport.close();
}
