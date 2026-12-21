import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/ui/app_select_field.dart';
import '../../core/l10n/account_strings.dart';
import '../../data/local/app_providers.dart';
import '../../data/local/auth_providers.dart';
import 'auth_connection_panel.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});
  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController(),
      _password = TextEditingController(),
      _confirmation = TextEditingController();
  final _scroll = ScrollController();
  bool _signUp = false, _visible = false;
  Timer? _mailTicker;
  int _lastMailWait = -1;
  @override
  void initState() {
    super.initState();
    _mailTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final state = ref.read(authControllerProvider);
      final wait = ref
          .read(authControllerProvider.notifier)
          .mailRetrySeconds(state.confirmationEmail ?? _email.text);
      if (wait != _lastMailWait) {
        _lastMailWait = wait;
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _mailTicker?.cancel();
    for (final c in [_email, _password, _confirmation]) c.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    await ref
        .read(authControllerProvider.notifier)
        .submit(email: _email.text, password: _password.text, signUp: _signUp);
    if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang,
        state = ref.watch(authControllerProvider);
    final controller = ref.read(authControllerProvider.notifier);
    final mailWait = controller.mailRetrySeconds(
      state.confirmationEmail ?? _email.text,
    );
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    return Scaffold(
      appBar: AppBar(title: Text(t('Account', 'Fiók', 'Cont'))),
      body: SafeArea(
        child: SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: state.account != null
                  ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.check_circle_outline, size: 48),
                  const SizedBox(height: 12),
                  Text(accountMessage(lang, 'signed_in')),
                  Text(state.account!.email ?? ''),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.maybePop(context),
                    child: Text(t('Continue', 'Folytatás', 'Continuă')),
                  ),
                ],
              )
                  : state.confirmationEmail != null
                  ? Column(
                key: const Key('pending-email-confirmation'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.mark_email_unread_outlined, size: 44),
                  const SizedBox(height: 16),
                  Text(
                    t(
                      'Confirm your email',
                      'Erősítsd meg az e-mail-címedet',
                      'Confirmă adresa de e-mail',
                    ),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  SelectableText(state.confirmationEmail!),
                  const SizedBox(height: 12),
                  Text(
                    t(
                      'Open the confirmation email and tap “Confirm email address”. Then return here and sign in with your email and password.',
                      'Nyisd meg a megerősítő levelet, és nyomd meg benne a „Confirm email address” hivatkozást. Ezután térj vissza ide, és jelentkezz be az e-mail-címeddel és jelszavaddal.',
                      'Deschide e-mailul de confirmare și apasă „Confirm email address”. Apoi revino aici și autentifică-te cu e-mailul și parola.',
                    ),
                  ),
                  const SizedBox(height: 16),
                  _feedback(lang, state),
                  FilledButton.icon(
                    key: const Key('auth-confirmed-sign-in'),
                    onPressed: state.busy
                        ? null
                        : () {
                      _email.text = state.confirmationEmail!;
                      controller.clearPendingConfirmation();
                      setState(() {
                        _signUp = false;
                        _visible = false;
                      });
                    },
                    icon: const Icon(Icons.login_rounded),
                    label: Text(
                      t(
                        'I confirmed my email — sign in',
                        'Megerősítettem — belépek',
                        'Am confirmat — mă autentific',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    key: const Key('auth-resend'),
                    onPressed: state.busy || mailWait > 0
                        ? null
                        : () =>
                        controller.resend(state.confirmationEmail!),
                    child: Text(
                      t(
                        mailWait > 0
                            ? 'Request again in ${mailWait}s'
                            : 'Resend confirmation link',
                        mailWait > 0
                            ? 'Újrakérés ${mailWait} mp múlva'
                            : 'Megerősítő link újraküldése',
                        mailWait > 0
                            ? 'Solicită din nou în ${mailWait}s'
                            : 'Retrimite linkul de confirmare',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    t(
                      'No email? Check Spam and Promotions. If you already confirmed this address, use sign in. Requesting another link does not guarantee delivery.',
                      'Nem érkezett levél? Nézd meg a Spam és a Promóciók mappát. Ha ezt a címet már megerősítetted, jelentkezz be. Az újrakérés önmagában nem igazolja a levél kézbesítését.',
                      'Nu ai primit e-mailul? Verifică Spam și Promoții. Dacă ai confirmat deja adresa, autentifică-te. O nouă solicitare nu garantează livrarea.',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: state.busy
                        ? null
                        : () {
                      controller.clearPendingConfirmation();
                      setState(() {
                        _signUp = true;
                      });
                    },
                    child: Text(
                      t(
                        'Use a different email',
                        'Másik e-mail-címet adok meg',
                        'Folosesc altă adresă',
                      ),
                    ),
                  ),
                ],
              )
                  : Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _feedback(lang, state),
                    AppChoiceGroup<bool>(
                      segments: [
                        ButtonSegment(
                          value: false,
                          label: Text(
                            t(
                              'Sign in',
                              'Bejelentkezés',
                              'Autentificare',
                            ),
                          ),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text(
                            t('Register', 'Regisztráció', 'Înregistrare'),
                          ),
                        ),
                      ],
                      selected: {_signUp},
                      onSelectionChanged: state.busy
                          ? null
                          : (value) =>
                          setState(() => _signUp = value.first),
                    ),
                    const SizedBox(height: 24),
                    AutofillGroup(
                      child: Column(
                        children: [
                          TextFormField(
                            key: const Key('auth-email'),
                            onChanged: (_) => setState(() {}),
                            controller: _email,
                            enabled: !state.busy,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            autocorrect: false,
                            decoration: InputDecoration(
                              labelText: t('Email', 'E-mail', 'E-mail'),
                            ),
                            validator: (value) =>
                            RegExp(
                              r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                            ).hasMatch(value?.trim() ?? '')
                                ? null
                                : t(
                              'Enter a valid email address.',
                              'Érvényes e-mail-címet adj meg.',
                              'Introdu o adresă de e-mail validă.',
                            ),
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            key: const Key('auth-password'),
                            controller: _password,
                            enabled: !state.busy,
                            obscureText: !_visible,
                            autocorrect: false,
                            enableSuggestions: false,
                            autofillHints: [
                              _signUp
                                  ? AutofillHints.newPassword
                                  : AutofillHints.password,
                            ],
                            decoration: InputDecoration(
                              labelText: t(
                                'Password',
                                'Jelszó',
                                'Parolă',
                              ),
                              suffixIcon: IconButton(
                                tooltip: t(
                                  'Show / hide password',
                                  'Jelszó mutatása/elrejtése',
                                  'Arată/ascunde parola',
                                ),
                                icon: Icon(
                                  _visible
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                ),
                                onPressed: () =>
                                    setState(() => _visible = !_visible),
                              ),
                            ),
                            validator: (value) =>
                            (value?.isNotEmpty ?? false) &&
                                (!_signUp || value!.length >= 8)
                                ? null
                                : t(
                              _signUp
                                  ? 'Use at least 8 characters.'
                                  : 'Enter your password.',
                              _signUp
                                  ? 'Legalább 8 karaktert adj meg.'
                                  : 'Add meg a jelszavad.',
                              _signUp
                                  ? 'Folosește cel puțin 8 caractere.'
                                  : 'Introdu parola.',
                            ),
                          ),
                          if (_signUp) ...[
                            const SizedBox(height: 20),
                            TextFormField(
                              key: const Key('auth-confirm-password'),
                              controller: _confirmation,
                              enabled: !state.busy,
                              obscureText: !_visible,
                              autocorrect: false,
                              enableSuggestions: false,
                              decoration: InputDecoration(
                                labelText: t(
                                  'Confirm password',
                                  'Jelszó újra',
                                  'Confirmă parola',
                                ),
                              ),
                              validator: (value) =>
                              value == _password.text
                                  ? null
                                  : t(
                                'Passwords do not match.',
                                'A két jelszó nem egyezik.',
                                'Parolele nu coincid.',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      key: const Key('auth-submit'),
                      onPressed: state.busy || (_signUp && mailWait > 0)
                          ? null
                          : _submit,
                      child: Text(
                        state.busy
                            ? t(
                          'Please wait…',
                          'Kérlek, várj…',
                          'Te rugăm să aștepți…',
                        )
                            : _signUp && mailWait > 0
                            ? t(
                          'Request again in ${mailWait}s',
                          'Újrakérés ${mailWait} mp múlva',
                          'Solicită din nou în ${mailWait}s',
                        )
                            : _signUp
                            ? t(
                          'Create account',
                          'Fiók létrehozása',
                          'Creează cont',
                        )
                            : t(
                          'Sign in',
                          'Bejelentkezés',
                          'Autentificare',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _feedback(String lang, AccountState state) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (state.notice == 'confirmation_sent')
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(accountMessage(lang, 'confirmation_sent')),
        ),
      if (state.error != null) ...[
        Text(
          accountMessage(lang, state.error!),
          key: const Key('auth-error'),
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        if (state.errorReference?.isNotEmpty == true)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SelectableText(
              '${accountText(lang, 'Reference', 'Hibakód', 'Referință')}: ${state.errorReference}',
              key: const Key('auth-error-reference'),
            ),
          ),
        if ({
          'connection_failed',
          'connection_timeout',
          'dns_failed',
          'tls_failed',
          'network_permission',
          'configuration_error',
          'unexpected_response',
          'client_error',
          'server_error',
        }.contains(state.error)) ...[
          const SizedBox(height: 20),
          const AuthConnectionPanel(),
        ],
        const SizedBox(height: 12),
      ],
    ],
  );
}
