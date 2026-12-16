import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/account_strings.dart';
import '../../data/local/app_providers.dart';
import '../../data/local/auth_providers.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});
  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController(),
      _password = TextEditingController(),
      _confirmation = TextEditingController(),
      _code = TextEditingController();
  bool _signUp = false, _visible = false;
  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang,
        state = ref.watch(authControllerProvider);
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    final controller = ref.read(authControllerProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: Text(t('Account', 'Fiók', 'Cont'))),
      body: SafeArea(
        child: SingleChildScrollView(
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
                    onPressed: () => Navigator.pop(context),
                    child: Text(t('Continue', 'Folytatás', 'Continuă')),
                  ),
                ],
              )
                  : Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<bool>(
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
                    const SizedBox(height: 20),
                    AutofillGroup(
                      child: Column(
                        children: [
                          TextFormField(
                            key: const Key('auth-email'),
                            controller: _email,
                            enabled: !state.busy,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            autocorrect: false,
                            textCapitalization: TextCapitalization.none,
                            decoration: InputDecoration(
                              labelText: t(
                                'Email address',
                                'E-mail-cím',
                                'Adresă de e-mail',
                              ),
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
                          const SizedBox(height: 12),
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
                                  'Show/hide password',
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
                            const SizedBox(height: 12),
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
                    const SizedBox(height: 16),
                    if (state.notice == 'confirmation_sent')
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          accountMessage(lang, 'confirmation_sent'),
                        ),
                      ),
                    if (state.error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          accountMessage(lang, state.error!),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    FilledButton(
                      onPressed: state.busy
                          ? null
                          : () {
                        if (_form.currentState!.validate())
                          controller.submit(
                            email: _email.text,
                            password: _password.text,
                            signUp: _signUp,
                          );
                      },
                      child: Text(
                        state.busy
                            ? t(
                          'Please wait…',
                          'Kérlek, várj…',
                          'Te rugăm să aștepți…',
                        )
                            : t(
                          _signUp ? 'Create account' : 'Sign in',
                          _signUp
                              ? 'Fiók létrehozása'
                              : 'Bejelentkezés',
                          _signUp
                              ? 'Creează cont'
                              : 'Autentificare',
                        ),
                      ),
                    ),
                    if (state.confirmationEmail != null) ...[
                      const SizedBox(height: 16),
                      TextField(
                        key: const Key('auth-confirmation-code'),
                        controller: _code,
                        enabled: !state.busy,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        decoration: InputDecoration(
                          labelText: t(
                            'Email confirmation code',
                            'E-mailben kapott megerősítő kód',
                            'Codul de confirmare din e-mail',
                          ),
                          helperText: t(
                            'If your email contains a code, enter it here. Otherwise use the confirmation link, then sign in.',
                            'Ha az e-mail kódot tartalmaz, itt megadhatod. Ha hivatkozást kaptál, nyisd meg, majd jelentkezz be.',
                            'Dacă e-mailul conține un cod, introdu-l aici. Altfel deschide linkul de confirmare, apoi autentifică-te.',
                          ),
                          helperMaxLines: 3,
                        ),
                      ),
                      OutlinedButton(
                        onPressed: state.busy
                            ? null
                            : () {
                          final code = _code.text.trim();
                          if (!RegExp(
                            r'^\d{6,10}$',
                          ).hasMatch(code)) {
                            ScaffoldMessenger.of(
                              context,
                            ).showSnackBar(
                              SnackBar(
                                content: Text(
                                  accountMessage(
                                    lang,
                                    'confirmation_invalid',
                                  ),
                                ),
                              ),
                            );
                            return;
                          }
                          controller.verify(
                            state.confirmationEmail!,
                            code,
                          );
                        },
                        child: Text(
                          t(
                            'Confirm email',
                            'E-mail megerősítése',
                            'Confirmă e-mailul',
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: state.busy
                            ? null
                            : () => controller.resend(
                          state.confirmationEmail!,
                        ),
                        child: Text(
                          t(
                            'Resend confirmation email',
                            'Megerősítő e-mail újraküldése',
                            'Retrimite e-mailul de confirmare',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
