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
  final String? error, notice, confirmationEmail, errorReference;
  const AccountState({
    this.account,
    this.busy = false,
    this.error,
    this.notice,
    this.confirmationEmail,
    this.errorReference,
  });
}

class AuthController extends StateNotifier<AccountState> {
  final AuthService service;
  final Duration requestTimeout;
  int _operation = 0;
  late final StreamSubscription<AuthAccount?> _subscription;
  AuthController(
      this.service, {
        this.requestTimeout = const Duration(seconds: 20),
      }) : super(AccountState(account: service.currentAccount)) {
    _subscription = service.changes.listen(
          (account) {
        if (mounted && account != state.account) {
          _operation++;
          state = AccountState(
            account: account,
            busy: false,
            notice: account != null
                ? 'signed_in'
                : state.account != null
                ? 'signed_out'
                : state.notice,
            confirmationEmail: account == null ? state.confirmationEmail : null,
          );
        }
      },
      onError: (Object error) {
        if (mounted) {
          _operation++;
          state = AccountState(
            account: service.currentAccount,
            error: authFailureCode(error),
            errorReference: authFailureReference(error),
          );
        }
      },
    );
  }
  Future<void> submit({
    required String email,
    required String password,
    required bool signUp,
  }) async {
    if (state.busy) return;
    final operation = ++_operation;
    state = AccountState(account: state.account, busy: true);
    try {
      final pending = signUp
          ? await service.signUp(email, password).timeout(requestTimeout)
          : false;
      if (!signUp)
        await service.signIn(email, password).timeout(requestTimeout);
      if (mounted && operation == _operation)
        state = AccountState(
          account: service.currentAccount,
          notice: pending ? 'confirmation_sent' : 'signed_in',
          confirmationEmail: pending ? email.trim() : null,
        );
    } catch (error) {
      if (mounted && operation == _operation)
        state = AccountState(
          account: service.currentAccount,
          error: authFailureCode(error),
          errorReference: authFailureReference(error),
          confirmationEmail: authFailureCode(error) == 'email_not_confirmed'
              ? email.trim()
              : null,
        );
    }
  }

  Future<void> resend(String email) async {
    if (state.busy) return;
    final operation = ++_operation;
    state = AccountState(
      account: state.account,
      busy: true,
      confirmationEmail: email,
    );
    try {
      await service.resendConfirmation(email).timeout(requestTimeout);
      if (mounted && operation == _operation)
        state = AccountState(
          account: service.currentAccount,
          notice: 'confirmation_sent',
          confirmationEmail: email,
        );
    } catch (error) {
      if (mounted && operation == _operation)
        state = AccountState(
          account: service.currentAccount,
          error: authFailureCode(error),
          errorReference: authFailureReference(error),
          confirmationEmail: email,
        );
    }
  }

  Future<void> signOut() async {
    if (state.busy) return;
    final operation = ++_operation;
    state = AccountState(account: state.account, busy: true);
    try {
      await service.signOut().timeout(requestTimeout);
      if (mounted && operation == _operation)
        state = const AccountState(notice: 'signed_out');
    } catch (error) {
      if (mounted && operation == _operation)
        state = AccountState(
          account: service.currentAccount,
          error: authFailureCode(error),
          errorReference: authFailureReference(error),
        );
    }
  }

  Future<void> verify(String email, String token) async {
    if (state.busy) return;
    final operation = ++_operation;
    state = AccountState(
      account: state.account,
      busy: true,
      confirmationEmail: email,
    );
    try {
      await service.verifyConfirmation(email, token).timeout(requestTimeout);
      if (mounted && operation == _operation)
        state = AccountState(
          account: service.currentAccount,
          notice: 'signed_in',
        );
    } catch (error) {
      if (mounted && operation == _operation)
        state = AccountState(
          account: service.currentAccount,
          error: authFailureCode(error),
          errorReference: authFailureReference(error),
          confirmationEmail: email,
        );
    }
  }

  void clearPendingConfirmation() {
    if (!state.busy) {
      _operation++;
      state = AccountState(account: service.currentAccount);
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
