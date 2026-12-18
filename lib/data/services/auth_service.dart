import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';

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
  }

  Future<bool> signUp(String email, String password) async {
    final result = await client.auth.signUp(
      email: email.trim(),
      password: password,
    );
    if (result.user == null)
      throw const AuthException(
        'The sign-up response did not contain a user.',
        code: 'unexpected_failure',
      );
    return result.session == null;
  }

  Future<void> resendConfirmation(String email) =>
      client.auth.resend(type: OtpType.signup, email: email.trim());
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
  if (error is AuthRetryableFetchException)
    return (int.tryParse(error.statusCode ?? '') ?? 0) >= 500
        ? 'server_error'
        : 'connection_failed';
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
      _ =>
      error.statusCode == '429'
          ? 'rate_limit'
          : (int.tryParse(error.statusCode ?? '') ?? 0) >= 500
          ? 'server_error'
          : 'auth_failed',
    };
  }
  return 'connection_failed';
}

/// Safe support details; never expose response bodies, passwords or tokens.
String? authFailureReference(Object error) {
  if (error is! AuthException) return null;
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
