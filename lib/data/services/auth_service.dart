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
    await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<bool> signUp(String email, String password) async {
    final result = await client.auth.signUp(
      email: email.trim(),
      password: password,
    );
    return result.session == null;
  }

  Future<void> resendConfirmation(String email) =>
      client.auth.resend(type: OtpType.signup, email: email.trim());
  Future<void> verifyConfirmation(String email, String token) async {
    await client.auth.verifyOTP(
      type: OtpType.signup,
      email: email.trim(),
      token: token.trim(),
    );
  }

  Future<void> signOut() => client.auth.signOut(scope: SignOutScope.local);
}

String authFailureCode(Object error) {
  if (error is AuthException) {
    return switch (error.code) {
      'invalid_credentials' => 'invalid_credentials',
      'email_not_confirmed' => 'email_not_confirmed',
      'otp_expired' => 'confirmation_invalid',
      'user_already_exists' || 'email_exists' => 'email_exists',
      'weak_password' => 'weak_password',
      'signup_disabled' || 'email_provider_disabled' => 'signup_disabled',
      'over_email_send_rate_limit' || 'over_request_rate_limit' => 'rate_limit',
      'session_not_found' || 'refresh_token_not_found' => 'session_expired',
      _ => 'auth_failed',
    };
  }
  return 'connection_failed';
}
