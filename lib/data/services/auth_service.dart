import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'connection_failures.dart';
import '../../core/config/app_config.dart';

class AuthAccount {
  final String id;
  final String? email;
  const AuthAccount(this.id, this.email);
  @override
  bool operator ==(Object other) =>
      other is AuthAccount && other.id == id && other.email == email;
  @override
  int get hashCode => Object.hash(id, email);
}

class AuthService {
  final SupabaseClient client;
  AuthService(this.client);
  Future<void> restoreStartupSession() async {
    final stored = client.auth.currentSession;
    if (stored == null || !stored.isExpired) return;
    // Supabase restores the saved session before initialize() returns, but
    // refreshes an expired token in the background. GoTrue coalesces this
    // request with its in-flight refresh. Do not render guest setup meanwhile.
    await client.auth.refreshSession().timeout(const Duration(seconds: 20));
    if (client.auth.currentSession?.isExpired == true) {
      throw const AuthException('Session recovery incomplete');
    }
  }

  AuthAccount? get currentAccount {
    final session = client.auth.currentSession;
    if (session == null ||
        session.isExpired ||
        session.accessToken.isEmpty ||
        session.user.isAnonymous)
      return null;
    return AuthAccount(session.user.id, session.user.email);
  }

  Stream<AuthAccount?> get changes =>
      client.auth.onAuthStateChange.map((_) => currentAccount);
  String? get accessToken =>
      currentAccount == null ? null : client.auth.currentSession?.accessToken;
  Future<void> signIn(String email, String password) async {
    final result = await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    if (result.session == null || currentAccount == null)
      throw const AuthException(
        'The sign-in response did not contain a usable session.',
        code: 'session_not_found',
      );
    if (result.session!.user.email?.trim().toLowerCase() !=
        email.trim().toLowerCase()) {
      await client.auth.signOut(scope: SignOutScope.local);
      throw const AuthException(
        'The account response did not match the requested account.',
        code: 'session_not_found',
      );
    }
  }

  Future<bool> signUp(String email, String password) async {
    if (currentAccount != null) {
      throw const AuthException(
        'Sign out before creating another account.',
        code: 'account_already_active',
      );
    }
    final result = await client.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: AppConfig.emailConfirmationRedirect,
    );
    if (result.user == null)
      throw const AuthException(
        'The sign-up response did not contain a user.',
        code: 'unexpected_failure',
      );
    // A successful HTTP response can deliberately hide an existing account.
    // Do not present an obfuscated user as a new confirmation email request.
    if (result.session == null &&
        (result.user!.emailConfirmedAt != null ||
            result.user!.identities?.isEmpty == true)) {
      throw const AuthException(
        'An account may already exist. Try signing in.',
        code: 'email_exists',
      );
    }
    return result.session == null;
  }

  Future<void> resendConfirmation(String email) => client.auth.resend(
    type: OtpType.signup,
    email: email.trim(),
    emailRedirectTo: AppConfig.emailConfirmationRedirect,
  );
  Future<void> verifyConfirmation(String email, String token) async {
    await client.auth.verifyOTP(
      type: OtpType.email,
      email: email.trim(),
      token: token.trim(),
    );
    if (currentAccount == null)
      throw const AuthException(
        'Email verification did not create a usable session.',
        code: 'session_not_found',
      );
  }

  Future<void> signOut() => client.auth.signOut(scope: SignOutScope.local);
}

String authFailureCode(Object error) {
  if (error is TimeoutException) return 'connection_timeout';
  if (error is AuthException &&
      (error.code == 'invalid_api_key' ||
          RegExp(
            r'invalid api key|no api key found|invalid jwt',
            caseSensitive: false,
          ).hasMatch(error.message)))
    return 'configuration_error';
  if (error is AuthException && error.code == 'over_email_send_rate_limit')
    return 'mail_rate_limit';
  if (error is AuthException && error.statusCode == '429') return 'rate_limit';
  if (error is AuthRetryableFetchException)
    return (int.tryParse(error.statusCode ?? '') ?? 0) >= 500
        ? 'server_error'
        : wrappedTransportFailureCode(error.message);
  if (error is AuthException) {
    return switch (error.code) {
      'invalid_credentials' => 'invalid_credentials',
      'email_not_confirmed' => 'email_not_confirmed',
      'otp_expired' => 'confirmation_invalid',
      'user_already_exists' || 'email_exists' => 'email_exists',
      'weak_password' => 'weak_password',
      'email_address_not_authorized' => 'mail_delivery_restricted',
      'email_address_invalid' => 'invalid_email',
      'validation_failed' => 'invalid_details',
      'captcha_failed' => 'captcha_required',
      'bad_jwt' || 'invalid_api_key' => 'configuration_error',
      'signup_disabled' || 'email_provider_disabled' => 'signup_disabled',
      'over_email_send_rate_limit' || 'over_request_rate_limit' => 'rate_limit',
      'session_not_found' || 'refresh_token_not_found' => 'session_expired',
      'account_already_active' => 'account_already_active',
      _ =>
      error.statusCode == '429'
          ? 'rate_limit'
          : (int.tryParse(error.statusCode ?? '') ?? 0) >= 500
          ? 'server_error'
          : 'auth_failed',
    };
  }
  return transportFailureCode(error) ?? 'client_error';
}

/// Safe support details; never expose response bodies, passwords or tokens.
String? authFailureReference(Object error) {
  if (error is AuthException &&
      authFailureCode(error) == 'configuration_error') {
    final status = int.tryParse(error.statusCode ?? '');
    return status == null
        ? 'configuration_error'
        : 'configuration_error • HTTP $status';
  }
  if (error is AuthRetryableFetchException && error.statusCode == null)
    return wrappedTransportFailureCode(error.message);
  if (error is! AuthException)
    return transportFailureCode(error) ??
        switch (error) {
          StateError() => 'client_state_error',
          ArgumentError() => 'client_argument_error',
          AssertionError() => 'client_assertion',
          FormatException() => 'client_format_error',
          _ => 'client_error',
        };
  final code = error.code;
  final safeCode = code != null && RegExp(r'^[a-z0-9_]{1,80}$').hasMatch(code)
      ? code
      : null;
  final status = int.tryParse(error.statusCode ?? '');
  final parts = [
    if (safeCode != null) safeCode,
    if (status != null) 'HTTP $status',
  ];
  return parts.isEmpty ? null : parts.join(' • ');
}
