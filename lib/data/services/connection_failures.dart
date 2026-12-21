import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;

String? transportFailureCode(Object error) {
  if (error is TimeoutException) return 'connection_timeout';
  if (error is HandshakeException || error is TlsException) return 'tls_failed';
  if (error is SocketException) {
    if ([1, 13].contains(error.osError?.errorCode)) return 'network_permission';
    final message = error.message.toLowerCase();
    if (message.contains('failed host lookup') ||
        message.contains('name or service not known') ||
        message.contains('no such host'))
      return 'dns_failed';
    return 'connection_failed';
  }
  if (error is http.ClientException || error is HttpException)
    return 'connection_failed';
  return null;
}

// GoTrue wraps transport exceptions as strings, losing their typed cause.
// Only inspect that transport wrapper, never parse an Auth API error message.
String wrappedTransportFailureCode(String transportMessage) {
  final m = transportMessage.toLowerCase();
  if (m.contains('handshakeexception') ||
      m.contains('tlsexception') ||
      m.contains('certificate_verify_failed'))
    return 'tls_failed';
  if (m.contains('socketexception') &&
      (m.contains('errno = 1)') ||
          m.contains('errno = 13)') ||
          m.contains('operation not permitted') ||
          m.contains('permission denied')))
    return 'network_permission';
  if (m.contains('failed host lookup') ||
      m.contains('name or service not known') ||
      m.contains('no such host is known'))
    return 'dns_failed';
  return 'connection_failed';
}
