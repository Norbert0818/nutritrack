import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/account_strings.dart';
import '../../data/local/app_providers.dart';
import '../../data/local/auth_providers.dart';
import '../../data/services/auth_connection_check.dart';

class AuthConnectionPanel extends ConsumerStatefulWidget {
  const AuthConnectionPanel({super.key});
  @override
  ConsumerState<AuthConnectionPanel> createState() =>
      _AuthConnectionPanelState();
}

class _AuthConnectionPanelState extends ConsumerState<AuthConnectionPanel> {
  bool _checking = false;
  AuthConnectionReport? _report;
  Future<void> check() async {
    if (_checking) return;
    setState(() => _checking = true);
    try {
      final report = await ref.read(authConnectionCheckerProvider).check();
      if (mounted) setState(() => _report = report);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          key: const Key('check-auth-connection'),
          onPressed: _checking ? null : check,
          icon: Icon(
            _checking
                ? Icons.hourglass_top_rounded
                : Icons.network_check_rounded,
          ),
          label: Text(
            accountText(
              lang,
              _checking ? 'Checking connection…' : 'Check server connection',
              _checking
                  ? 'Kapcsolat ellenőrzése…'
                  : 'Szerverkapcsolat ellenőrzése',
              _checking
                  ? 'Se verifică conexiunea…'
                  : 'Verifică legătura cu serverul',
            ),
          ),
        ),
        if (_report != null) ...[
          const SizedBox(height: 8),
          SelectableText(
            '${accountText(lang, 'Server', 'Szerver', 'Server')}: ${ref.read(authConnectionCheckerProvider).hostLabel}\n${accountText(lang, 'Public key identifier', 'Publikus kulcs azonosítója', 'Identificator cheie publică')}: ${ref.read(authConnectionCheckerProvider).keyLabel}',
            key: const Key('auth-config-identity'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Text(
            accountMessage(lang, _report!.code),
            key: const Key('auth-connection-result'),
          ),
          if (_report!.reference != null)
            SelectableText(
              _report!.reference!,
              key: const Key('auth-connection-reference'),
            ),
        ],
      ],
    );
  }
}
