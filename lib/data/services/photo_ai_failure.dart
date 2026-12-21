import 'dart:convert';

/// Only known machine codes and HTTP statuses may reach UI/support details.
/// Never expose a raw provider body, image, token, key or exception message.
class PhotoAiFailure implements Exception {
  final String code;
  final String? reference;
  const PhotoAiFailure(this.code, {this.reference});

  static const _codes = {
    'login_required',
    'not_configured',
    'no_food',
    'invalid_image',
    'invalid_request',
    'invalid_result',
    'analysis_failed',
    'daily_limit',
    'monthly_limit',
    'shared_daily_limit',
    'shared_monthly_limit',
    'shared_rate_limit',
    'provider_limit',
    'rate_limit',
    'budget_disabled',
    'provider_key_rejected',
    'provider_model_unavailable',
    'provider_request_rejected',
    'provider_unavailable',
    'provider_timeout',
    'auth_unavailable',
  };
  factory PhotoAiFailure.http(int status, dynamic body) {
    dynamic data = body;
    if (data is String && data.length <= 8192) {
      try {
        data = jsonDecode(data);
      } on FormatException {
        data = null;
      }
    }
    final serverCode = data is Map ? data['error'] : null;
    final platformCode = data is Map ? data['code'] : null;
    final code = platformCode == 'BOOT_ERROR'
        ? 'function_boot_failed'
        : status == 401 || status == 403
        ? 'login_required'
        : _codes.contains(serverCode)
        ? serverCode as String
        : status == 404
        ? 'not_configured'
        : status == 405
        ? 'deployment_outdated'
        : status == 429
        ? 'rate_limit'
        : status == 504
        ? 'provider_timeout'
        : status >= 500
        ? 'server_error'
        : 'analysis_failed';
    final providerRef = data is Map ? data['reference'] : null;
    const safeProviderRefs = {
      'provider_http_400',
      'provider_http_401',
      'provider_http_403',
      'provider_http_404',
      'provider_http_408',
      'provider_http_429',
      'provider_http_500',
      'provider_http_502',
      'provider_http_503',
      'provider_http_504',
    };
    final safeCode =
    const {
      'BOOT_ERROR',
      'WORKER_ERROR',
      'WORKER_RESOURCE_LIMIT',
      'WORKER_LIMIT',
    }.contains(platformCode)
        ? platformCode as String
        : null;
    return PhotoAiFailure(
      code,
      reference: [
        'HTTP $status',
        if (safeCode != null) safeCode,
        if (safeProviderRefs.contains(providerRef)) providerRef as String,
        if (_codes.contains(serverCode)) serverCode as String,
      ].join(' · '),
    );
  }
}
