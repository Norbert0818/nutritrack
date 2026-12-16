import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/auth_service.dart';

final authServiceProvider = Provider<AuthService>(
      (ref) => AuthService(Supabase.instance.client),
);

class AccountState {
  final AuthAccount? account;
  final bool busy;
  final String? error, notice, confirmationEmail;
  const AccountState({
    this.account,
    this.busy = false,
    this.error,
    this.notice,
    this.confirmationEmail,
  });
}

class AuthController extends StateNotifier<AccountState> {
  final AuthService service;
  late final StreamSubscription<AuthAccount?> _subscription;
  AuthController(this.service)
      : super(AccountState(account: service.currentAccount)) {
    _subscription = service.changes.listen(
          (account) {
        if (mounted)
          state = AccountState(
            account: account,
            busy: state.busy,
            notice: account != null ? 'signed_in' : state.notice,
            confirmationEmail: state.confirmationEmail,
          );
      },
      onError: (Object error) {
        if (mounted)
          state = AccountState(
            account: service.currentAccount,
            error: authFailureCode(error),
          );
      },
    );
  }
  Future<void> submit({
    required String email,
    required String password,
    required bool signUp,
  }) async {
    if (state.busy) return;
    state = AccountState(account: state.account, busy: true);
    try {
      final pending = signUp ? await service.signUp(email, password) : false;
      if (!signUp) await service.signIn(email, password);
      if (mounted)
        state = AccountState(
          account: service.currentAccount,
          notice: pending ? 'confirmation_sent' : 'signed_in',
          confirmationEmail: pending ? email.trim() : null,
        );
    } catch (error) {
      if (mounted)
        state = AccountState(
          account: service.currentAccount,
          error: authFailureCode(error),
          confirmationEmail: authFailureCode(error) == 'email_not_confirmed'
              ? email.trim()
              : null,
        );
    }
  }

  Future<void> resend(String email) async {
    if (state.busy) return;
    state = AccountState(
      account: state.account,
      busy: true,
      confirmationEmail: email,
    );
    try {
      await service.resendConfirmation(email);
      if (mounted)
        state = AccountState(
          account: service.currentAccount,
          notice: 'confirmation_sent',
          confirmationEmail: email,
        );
    } catch (error) {
      if (mounted)
        state = AccountState(
          account: service.currentAccount,
          error: authFailureCode(error),
          confirmationEmail: email,
        );
    }
  }

  Future<void> signOut() async {
    if (state.busy) return;
    state = AccountState(account: state.account, busy: true);
    try {
      await service.signOut();
      if (mounted) state = const AccountState(notice: 'signed_out');
    } catch (error) {
      if (mounted)
        state = AccountState(
          account: service.currentAccount,
          error: authFailureCode(error),
        );
    }
  }

  Future<void> verify(String email, String token) async {
    if (state.busy) return;
    state = AccountState(
      account: state.account,
      busy: true,
      confirmationEmail: email,
    );
    try {
      await service.verifyConfirmation(email, token);
      if (mounted)
        state = AccountState(
          account: service.currentAccount,
          notice: 'signed_in',
        );
    } catch (error) {
      if (mounted)
        state = AccountState(
          account: service.currentAccount,
          error: authFailureCode(error),
          confirmationEmail: email,
        );
    }
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}

final authControllerProvider =
StateNotifierProvider<AuthController, AccountState>(
      (ref) => AuthController(ref.watch(authServiceProvider)),
);
final currentAccountProvider = Provider<AuthAccount?>(
      (ref) => ref.watch(authControllerProvider.select((state) => state.account)),
);
