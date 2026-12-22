import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/account_strings.dart';
import '../../core/l10n/food_strings.dart';
import '../../core/ui/app_theme.dart';
import '../../data/local/app_providers.dart';
import '../../data/local/auth_providers.dart';
import '../../data/local/community_product_providers.dart';
import '../../data/models/models.dart';
import 'product_forms.dart';

class CommunityProductsBrowser extends ConsumerStatefulWidget {
  final String query;
  final ValueChanged<CustomFoodItem> onSelected;
  const CommunityProductsBrowser({
    super.key,
    this.query = '',
    required this.onSelected,
  });
  @override
  ConsumerState<CommunityProductsBrowser> createState() =>
      _CommunityProductsBrowserState();
}

class _CommunityProductsBrowserState
    extends ConsumerState<CommunityProductsBrowser> {
  Timer? _debounce;
  late String _query;
  int _lastPage = 0;
  @override
  void initState() {
    super.initState();
    _query = widget.query;
  }

  @override
  void didUpdateWidget(covariant CommunityProductsBrowser oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 350), () {
        if (mounted)
          setState(() {
            _query = widget.query;
            _lastPage = 0;
          });
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    final pages = [
      for (var i = 0; i <= _lastPage; i++)
        ref.watch(communityProductsProvider((_query, i))),
    ];
    final foods = [for (final page in pages) ...?page.asData?.value];
    final loading = pages.any((p) => p.isLoading),
        failed = pages.any((p) => p.hasError);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(communityProductsProvider);
        try {
          await ref.read(communityProductsProvider((_query, 0)).future);
        } catch (_) {}
      },
      child: ListView(
        key: ValueKey('community-list-$_query'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
        children: [
          Text(
            t(
              'Shared by the community',
              'Közös terméktár',
              'Produsele comunității',
            ),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            t(
              'Add a product once, then everyone can use its label. User-entered values; check the package when choosing.',
              'Egy terméket elég egyszer felvinni, utána más is használhatja. Felhasználói adatok; választáskor ellenőrizd a csomagolást.',
              'Un produs se adaugă o dată, apoi îl poate folosi oricine. Date introduse de utilizatori; verifică eticheta la alegere.',
            ),
            style: const TextStyle(color: NutriColors.muted),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<CustomFoodItem>(
                builder: (_) => const ProductForm(),
              ),
            ),
            icon: const Icon(Icons.add_rounded),
            label: Text(t('New product', 'Új termék', 'Produs nou')),
          ),
          const SizedBox(height: 12),
          const ProductSharingStatus(),
          for (final food in foods)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.groups_outlined,
                    color: NutriColors.primary,
                  ),
                  title: Text(
                    food.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${food.storeHint?.isNotEmpty == true ? '${food.storeHint} · ' : ''}${FoodStrings.number(food.per100.kcal)} kcal / 100 ${food.unit}\n${t('Community label', 'Felhasználói címkeadat', 'Etichetă din comunitate')}',
                  ),
                  onTap: () => widget.onSelected(food),
                  trailing: PopupMenuButton<String>(
                    tooltip: t('Options', 'Lehetőségek', 'Opțiuni'),
                    onSelected: (_) => _report(food, lang),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'report',
                        child: Text(
                          t(
                            'Report incorrect data',
                            'Hibás adat jelzése',
                            'Raportează date greșite',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (failed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                children: [
                  Text(
                    t(
                      'The shared catalogue could not be loaded. Your own products are still available. The v14 database setup and a connection are required.',
                      'A közös terméktár nem töltődött be. A saját termékeid továbbra is elérhetők. A v14 adatbázis-beállítása és kapcsolat szükséges.',
                      'Catalogul comun nu s-a încărcat. Produsele proprii rămân disponibile. Sunt necesare configurarea bazei v14 și conexiunea.',
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => ref.invalidate(communityProductsProvider),
                    icon: const Icon(Icons.refresh),
                    label: Text(t('Retry', 'Újrapróbálás', 'Reîncearcă')),
                  ),
                ],
              ),
            ),
          if (!loading && !failed && foods.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                t(
                  'No shared products here yet. Save a new product while signed in to share its label.',
                  'Még nincs itt közös termék. Bejelentkezve ments új terméket, és a címkeadatai megjelennek másoknál is.',
                  'Nu există încă produse comune aici. Salvează un produs nou când ești autentificat pentru a-i partaja eticheta.',
                ),
              ),
            ),
          if (!loading && !failed && pages.last.asData?.value.length == 40)
            OutlinedButton(
              onPressed: () => setState(() => _lastPage++),
              child: Text(
                t('Load more', 'További termékek', 'Încarcă mai multe'),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _report(CustomFoodItem food, String lang) async {
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    final owner = ref.read(currentAccountProvider)?.id;
    if (owner == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t(
              'Sign in from your profile to report a label.',
              'A jelzéshez jelentkezz be a profilodnál.',
              'Autentifică-te din profil pentru a raporta eticheta.',
            ),
          ),
        ),
      );
      return;
    }
    final service = ref.read(communityProductServiceProvider);
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _LabelReportDialog(lang: lang),
    );
    if (reason == null ||
        !mounted ||
        ref.read(currentAccountProvider)?.id != owner)
      return;
    try {
      await service
          .report(food.id, reason)
          .timeout(const Duration(seconds: 15));
      if (mounted && ref.read(currentAccountProvider)?.id == owner)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Report saved for review.',
                'A jelzést ellenőrzésre mentettük.',
                'Raportul a fost salvat pentru verificare.',
              ),
            ),
          ),
        );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Report could not be sent. Retry later.',
                'A jelzést nem sikerült elküldeni. Próbáld újra később.',
                'Raportul nu s-a putut trimite. Reîncearcă mai târziu.',
              ),
            ),
          ),
        );
    }
  }
}

class ProductSharingStatus extends ConsumerWidget {
  const ProductSharingStatus({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(productSharingProvider),
        lang = ref.watch(profileProvider).lang;
    if (s.pending.isEmpty &&
        !s.outcomes.values.any((v) => ['conflict', 'blocked'].contains(v)))
      return const SizedBox.shrink();
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    final guest = ref.watch(currentAccountProvider) == null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (s.pending.isNotEmpty)
                Text(
                  guest
                      ? t(
                    'Saved on this device. Sign in to share products from your account.',
                    'Ezen a készüléken elmentve. A fiókod termékeinek megosztásához jelentkezz be.',
                    'Salvat pe dispozitiv. Autentifică-te pentru a partaja produsele contului.',
                  )
                      : t(
                    '${s.pending.length} product label(s) waiting to be shared.',
                    '${s.pending.length} termék címkeadata vár megosztásra.',
                    '${s.pending.length} etichete de produse așteaptă partajarea.',
                  ),
                ),
              if (s.outcomes.values.contains('conflict'))
                Text(
                  t(
                    'An existing shared label has different values. Your own version is saved; the shared record was not overwritten. You can report the difference.',
                    'Egy meglévő közös címke értékei eltérnek. A saját változatod elmentve; a közös adatot nem írtuk felül. Eltérésnél használhatod a hibajelzést.',
                    'O etichetă comună are valori diferite. Versiunea proprie este salvată; înregistrarea comună nu a fost suprascrisă. Poți raporta diferența.',
                  ),
                ),
              if (s.outcomes.values.contains('blocked'))
                Text(
                  t(
                    'A label is awaiting moderation and was not published. Your own copy remains available.',
                    'Egy címke ellenőrzésre vár, ezért nem került közzé. A saját példányod elérhető marad.',
                    'O etichetă așteaptă verificarea și nu a fost publicată. Copia proprie rămâne disponibilă.',
                  ),
                ),
              if (s.pending.isNotEmpty && !guest)
                TextButton.icon(
                  onPressed: s.busy
                      ? null
                      : () => ref.read(productSharingProvider.notifier).flush(),
                  icon: const Icon(Icons.sync),
                  label: Text(
                    s.busy
                        ? t('Sharing…', 'Megosztás…', 'Se partajează…')
                        : t(
                      'Retry sharing',
                      'Megosztás újra',
                      'Reîncearcă partajarea',
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LabelReportDialog extends StatefulWidget {
  final String lang;
  const _LabelReportDialog({required this.lang});
  @override
  State<_LabelReportDialog> createState() => _LabelReportDialogState();
}

class _LabelReportDialogState extends State<_LabelReportDialog> {
  final _text = TextEditingController();
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String hu, String ro) =>
        accountText(widget.lang, en, hu, ro);
    return AlertDialog(
      title: Text(
        t(
          'Report incorrect label',
          'Hibás címkeadat jelzése',
          'Raportează eticheta greșită',
        ),
      ),
      content: TextField(
        controller: _text,
        maxLength: 500,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(
          labelText: t(
            'What differs from the package?',
            'Mi tér el a csomagolástól?',
            'Ce diferă de ambalaj?',
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('Cancel', 'Mégse', 'Anulează')),
        ),
        FilledButton(
          onPressed: () {
            if (_text.text.trim().isNotEmpty)
              Navigator.pop(context, _text.text.trim());
          },
          child: Text(t('Send report', 'Jelzés küldése', 'Trimite raportul')),
        ),
      ],
    );
  }
}
