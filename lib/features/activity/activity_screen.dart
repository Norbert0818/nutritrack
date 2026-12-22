import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/l10n/account_strings.dart';
import '../../core/l10n/food_strings.dart';
import '../../core/ui/app_theme.dart';
import '../../core/ui/motion.dart';
import '../../core/utils/diary_food.dart';
import '../../data/local/activity_providers.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/activity.dart';

String _t(String lang, String en, String hu, String ro) =>
    accountText(lang, en, hu, ro);
String _number(num value) => FoodStrings.number(value.toDouble());
IconData _icon(String category) => switch (category) {
  'walk' => Icons.directions_walk_rounded,
  'run' => Icons.directions_run_rounded,
  'bike' => Icons.directions_bike_rounded,
  'fitness' => Icons.fitness_center_rounded,
  'home' => Icons.cleaning_services_outlined,
  _ => Icons.bolt_rounded,
};
String _normalize(String value) {
  const accents = 'áéíóöőúüűăâîșşțţ', plain = 'aeiooouuuaaisstt';
  var text = value.toLowerCase();
  for (var i = 0; i < accents.length; i++) {
    text = text.replaceAll(accents[i], plain[i]);
  }
  return text;
}

/// Also used in the diary; exercise calories never inflate the food budget.
class ActivitySummaryCard extends ConsumerWidget {
  final String date;
  final VoidCallback? onTap;
  const ActivitySummaryCard({super.key, required this.date, this.onTap});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(profileProvider).lang;
    final logs = ref.watch(activityProvider).entriesFor(date);
    final kcal = logs.fold<double>(0, (s, e) => s + e.activeKcal);
    final minutes = logs.fold<double>(0, (s, e) => s + e.minutes);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap:
        onTap ??
                () => Navigator.push(
              context,
              AppPageRoute(builder: (_) => const ActivityScreen()),
            ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: NutriColors.primary.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.directions_run_rounded,
                  color: NutriColors.primary,
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _t(lang, 'Movement', 'Mozgás', 'Mișcare'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '≈ ${kcal.round()} kcal · ${_number(minutes)} min',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: NutriColors.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _t(
                        lang,
                        'Active energy • logged separately',
                        'Aktív energia • külön naplózva',
                        'Energie activă • înregistrată separat',
                      ),
                      style: const TextStyle(
                        color: NutriColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});
  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen> {
  String _query = '', _filter = 'all';
  final Set<String> _busy = {};
  bool _opening = false;
  Future<void> _action(String key, Future<void> Function() action) async {
    if (_busy.contains(key)) return;
    setState(() => _busy.add(key));
    try {
      await action();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _t(
                ref.read(profileProvider).lang,
                'Could not save. Try again.',
                'Nem sikerült menteni. Próbáld újra.',
                'Nu s-a putut salva. Reîncearcă.',
              ),
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  Future<void> _open(Widget page) async {
    if (_opening) return;
    _opening = true;
    try {
      await Navigator.push(context, AppPageRoute(builder: (_) => page));
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider),
        state = ref.watch(activityProvider);
    final date = ref.watch(selectedDateProvider), lang = profile.lang;
    final logs = state.entriesFor(date);
    final favorites = state.favorites;
    final activities =
    state.definitions
        .where(
          (a) =>
      (_filter != 'favorites' || favorites.contains(a.id)) &&
          (_filter != 'custom' || a.custom) &&
          _normalize(
            '${a.en} ${a.hu} ${a.ro}',
          ).contains(_normalize(_query)),
    )
        .toList()
      ..sort((a, b) {
        final fav = (favorites.contains(b.id) ? 1 : 0).compareTo(
          favorites.contains(a.id) ? 1 : 0,
        );
        return fav != 0 ? fav : a.name(lang).compareTo(b.name(lang));
      });
    String t(String en, String hu, String ro) => _t(lang, en, hu, ro);
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Movement', 'Mozgás', 'Mișcare')),
        actions: [
          IconButton(
            tooltip: t(
              'How estimates work',
              'Hogyan számolunk?',
              'Cum se calculează?',
            ),
            onPressed: () => _showInfo(context, lang),
            icon: const Icon(Icons.info_outline_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(const CustomActivityForm()),
        icon: const Icon(Icons.add_rounded),
        label: Text(t('Own activity', 'Saját mozgás', 'Activitate proprie')),
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () => ref.read(activityProvider.notifier).syncNow(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: DateTime.parse(date),
                      firstDate: DateTime(2025),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null && mounted)
                      ref.read(selectedDateProvider.notifier).state =
                          DateFormat('yyyy-MM-dd').format(picked);
                  },
                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text(
                    DateFormat.yMMMd(lang).format(DateTime.parse(date)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              AppReveal(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.local_fire_department_outlined,
                              color: NutriColors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                t(
                                  'Estimated active energy',
                                  'Becsült aktív energia',
                                  'Energie activă estimată',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '≈ ${logs.fold<double>(0, (s, e) => s + e.activeKcal).round()} kcal',
                          style: const TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            color: NutriColors.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 20,
                          runSpacing: 8,
                          children: [
                            Text(
                              '${_number(logs.fold<double>(0, (s, e) => s + e.minutes))} min',
                            ),
                            Text(
                              '${logs.length} ${t('entries', 'bejegyzés', 'înregistrări')}',
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          t(
                            'Above-resting energy. Your food target stays the same: its activity factor already accounts for regular movement.',
                            'A nyugalmi energia feletti többlet. Az étkezési cél változatlan: az aktivitási szorzó már számol a rendszeres mozgással.',
                            'Energia peste repaus. Obiectivul alimentar rămâne același: factorul de activitate include deja mișcarea obișnuită.',
                          ),
                          style: const TextStyle(color: NutriColors.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (state.syncing)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              if (state.syncFailed)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t(
                              'Saved on this device. Cloud sync could not finish.',
                              'A készüléken elmentve. A felhőszinkron még nem sikerült.',
                              'Salvat pe acest dispozitiv. Sincronizarea în cloud nu s-a finalizat.',
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () =>
                                ref.read(activityProvider.notifier).syncNow(),
                            icon: const Icon(Icons.sync_rounded),
                            label: Text(
                              t(
                                'Retry sync',
                                'Szinkron újra',
                                'Reîncearcă sincronizarea',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              Text(
                t('Activity diary', 'Mozgásnapló', 'Jurnal de mișcare'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (logs.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    t(
                      'Choose an activity below to log your first session.',
                      'Válassz alább egy mozgást az első bejegyzéshez.',
                      'Alege mai jos o activitate pentru prima înregistrare.',
                    ),
                    style: const TextStyle(color: NutriColors.muted),
                  ),
                ),
              for (final entry in logs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
                      leading: Icon(
                        _icon(entry.activity.category),
                        color: NutriColors.primary,
                      ),
                      title: Text(
                        entry.activity.name(lang),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(
                          '${_number(entry.minutes)} min · ≈ ${entry.activeKcal.round()} kcal\n${_number(entry.weightKg)} kg',
                        ),
                      ),
                      onTap: () => _open(
                        ActivityLogForm(
                          activity: entry.activity,
                          date: date,
                          initial: entry,
                        ),
                      ),
                      trailing: PopupMenuButton<String>(
                        tooltip: t('Options', 'Lehetőségek', 'Opțiuni'),
                        onSelected: (value) async {
                          if (value == 'edit') {
                            await _open(
                              ActivityLogForm(
                                activity: entry.activity,
                                date: date,
                                initial: entry,
                              ),
                            );
                            return;
                          }
                          final scope = ref.read(hiveCacheProvider).scope;
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: Text(
                                t(
                                  'Delete this entry?',
                                  'Törlöd a bejegyzést?',
                                  'Ștergi această înregistrare?',
                                ),
                              ),
                              content: Text(entry.activity.name(lang)),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: Text(t('Cancel', 'Mégse', 'Anulează')),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: Text(t('Delete', 'Törlés', 'Șterge')),
                                ),
                              ],
                            ),
                          );
                          if (ok == true &&
                              mounted &&
                              ref.read(hiveCacheProvider).scope == scope) {
                            await _action(
                              entry.id,
                                  () => ref
                                  .read(activityProvider.notifier)
                                  .removeEntry(entry),
                            );
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'edit',
                            child: Text(t('Edit', 'Szerkesztés', 'Editează')),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(t('Delete', 'Törlés', 'Șterge')),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Text(
                t('Find your movement', 'Válassz mozgást', 'Alege mișcarea'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('activity-search'),
                onChanged: (v) => setState(() => _query = v.trim()),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: t(
                    'Search walking, cycling…',
                    'Séta, kerékpározás keresése…',
                    'Caută mers, ciclism…',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final option in [
                    ('all', t('All', 'Összes', 'Toate')),
                    ('favorites', t('Favorites', 'Kedvencek', 'Favorite')),
                    (
                    'custom',
                    t('My activities', 'Saját mozgások', 'Activitățile mele'),
                    ),
                  ])
                    ChoiceChip(
                      label: Text(option.$2),
                      selected: _filter == option.$1,
                      onSelected: (_) => setState(() => _filter = option.$1),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (activities.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    t(
                      'No activities here yet. Star one or create your own.',
                      'Még nincs ilyen mozgás. Jelölj kedvencet, vagy hozz létre sajátot.',
                      'Nu există încă activități aici. Marchează o favorită sau creează una proprie.',
                    ),
                  ),
                ),
              for (var i = 0; i < activities.length; i++) ...[
                if (i == 0 && favorites.contains(activities[i].id))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      t('Your favorites', 'Kedvenceid', 'Favoritele tale'),
                      style: const TextStyle(
                        color: NutriColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (i > 0 &&
                    favorites.contains(activities[i - 1].id) &&
                    !favorites.contains(activities[i].id))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      t(
                        'More activities',
                        'További mozgások',
                        'Alte activități',
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                _activityTile(
                  activities[i],
                  lang,
                  favorites.contains(activities[i].id),
                  date,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _activityTile(
      ActivityDefinition activity,
      String lang,
      bool favorite,
      String date,
      ) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Card(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
        leading: Icon(_icon(activity.category), color: NutriColors.secondary),
        title: Text(
          activity.name(lang),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            activity.met == null
                ? '${_number(activity.activeKcalPerHour!)} ${_t(lang, 'active kcal/hour • custom', 'aktív kcal/óra • saját', 'kcal active/oră • propriu')}'
                : '${_number(activity.met!)} MET${activity.custom ? ' · ${_t(lang, 'custom', 'saját', 'propriu')}' : ''}',
          ),
        ),
        onTap: () => _open(ActivityLogForm(activity: activity, date: date)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: ValueKey('favorite-${activity.id}'),
              tooltip: _t(lang, 'Favorite', 'Kedvenc', 'Favorită'),
              onPressed: _busy.contains(activity.id)
                  ? null
                  : () => _action(
                activity.id,
                    () => ref
                    .read(activityProvider.notifier)
                    .toggleFavorite(activity.id),
              ),
              icon: Icon(
                favorite ? Icons.star_rounded : Icons.star_border_rounded,
                color: favorite ? NutriColors.primary : NutriColors.muted,
              ),
            ),
            if (activity.custom)
              IconButton(
                tooltip: _t(lang, 'Edit', 'Szerkesztés', 'Editează'),
                onPressed: () => _open(CustomActivityForm(initial: activity)),
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _showInfo(BuildContext context, String lang) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(
      _t(
        lang,
        'About active energy',
        'Az aktív energiáról',
        'Despre energia activă',
      ),
    ),
    content: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _t(
              lang,
              'MET estimates describe an activity’s intensity. We show energy above rest: (MET − 1) × body weight (kg) × hours. Total energy during the session includes resting energy too.',
              'A MET a mozgás intenzitását írja le. A nyugalom feletti energiát mutatjuk: (MET − 1) × testsúly (kg) × órák. A mozgás alatti teljes energia a nyugalmi energiát is tartalmazza.',
              'MET descrie intensitatea mișcării. Afișăm energia peste repaus: (MET − 1) × greutate (kg) × ore. Energia totală din timpul sesiunii include și repausul.',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _t(
              lang,
              'The preset values come from the 2024 Adult Compendium (19–59 years). These are estimates, not measurements. Your own kcal/hour values are prorated by time only. Saved sessions keep their original values.',
              'Az előre megadott értékek a 2024 Adult Compendiumból származnak (19–59 év). Becsült, nem mért adatok. A saját kcal/óra értékeket csak az idővel arányosítjuk. A mentett bejegyzések megőrzik az eredeti értékeket.',
              'Valorile predefinite provin din 2024 Adult Compendium (19–59 ani). Sunt estimări, nu măsurători. Valorile proprii kcal/oră sunt proporționale doar cu timpul. Sesiunile salvate păstrează valorile originale.',
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Herrmann et al. (2024), Journal of Sport and Health Science 13(1), 6–12.',
          ),
          TextButton(
            onPressed: () => launchUrl(
              Uri.parse('https://pacompendium.com/'),
              mode: LaunchMode.externalApplication,
            ),
            child: const Text('pacompendium.com ↗'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(_t(lang, 'Close', 'Bezárás', 'Închide')),
      ),
    ],
  ),
);

class ActivityLogForm extends ConsumerStatefulWidget {
  final ActivityDefinition activity;
  final String date;
  final ActivityEntry? initial;
  const ActivityLogForm({
    super.key,
    required this.activity,
    required this.date,
    this.initial,
  });
  @override
  ConsumerState<ActivityLogForm> createState() => _ActivityLogFormState();
}

class _ActivityLogFormState extends ConsumerState<ActivityLogForm> {
  final _form = GlobalKey<FormState>();
  final _minutes = TextEditingController(),
      _weight = TextEditingController(),
      _note = TextEditingController();
  late final String _scope;
  bool _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _scope = ref.read(hiveCacheProvider).scope;
    _minutes.text = _number(widget.initial?.minutes ?? 30);
    _weight.text = _number(
      widget.initial?.weightKg ?? ref.read(profileProvider).weightKg,
    );
    _note.text = widget.initial?.note ?? '';
  }

  @override
  void dispose() {
    _minutes.dispose();
    _weight.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;
    String t(String en, String hu, String ro) => _t(lang, en, hu, ro);
    final minutes = DiaryFood.number(_minutes.text),
        weight = DiaryFood.number(_weight.text);
    final valid =
        minutes != null &&
            minutes.isFinite &&
            minutes > 0 &&
            minutes <= 1440 &&
            weight != null &&
            weight.isFinite &&
            weight >= 20 &&
            weight <= 500;
    final energy = valid ? widget.activity.activeKcal(minutes, weight) : null;
    final gross = valid ? widget.activity.grossKcal(minutes, weight) : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          t('Log movement', 'Mozgás rögzítése', 'Înregistrează mișcarea'),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      _icon(widget.activity.category),
                      size: 48,
                      color: NutriColors.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      widget.activity.name(lang),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      DateFormat.yMMMd(
                        lang,
                      ).format(DateTime.parse(widget.date)),
                      style: const TextStyle(color: NutriColors.muted),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      key: const Key('activity-minutes'),
                      controller: _minutes,
                      enabled: !_saving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: t('Duration', 'Időtartam', 'Durată'),
                        suffixText: 'min',
                      ),
                      validator: (_) =>
                      minutes != null &&
                          minutes.isFinite &&
                          minutes > 0 &&
                          minutes <= 1440
                          ? null
                          : t(
                        'Enter 0–1440 minutes, above zero.',
                        '0-nál több, legfeljebb 1440 percet adj meg.',
                        'Introdu o durată peste 0, de maximum 1440 minute.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final amount in [15, 30, 45, 60, 90])
                          ActionChip(
                            label: Text('$amount min'),
                            onPressed: _saving
                                ? null
                                : () =>
                                setState(() => _minutes.text = '$amount'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      key: const Key('activity-weight'),
                      controller: _weight,
                      enabled: !_saving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: t(
                          'Body weight for this session',
                          'Testsúly ennél a mozgásnál',
                          'Greutate pentru această sesiune',
                        ),
                        suffixText: 'kg',
                      ),
                      validator: (_) =>
                      weight != null &&
                          weight.isFinite &&
                          weight >= 20 &&
                          weight <= 500
                          ? null
                          : t(
                        'Enter 20–500 kg.',
                        '20–500 kg közötti értéket adj meg.',
                        'Introdu între 20 și 500 kg.',
                      ),
                    ),
                    const SizedBox(height: 20),
                    AnimatedSize(
                      duration: motionDuration(context),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t(
                                  'Estimated active energy',
                                  'Becsült aktív energia',
                                  'Energie activă estimată',
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                energy == null
                                    ? '— kcal'
                                    : '≈ ${energy.round()} kcal',
                                style: const TextStyle(
                                  fontSize: 32,
                                  color: NutriColors.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (gross != null)
                                Text(
                                  '${t('Including resting energy', 'Nyugalmi energiával együtt', 'Inclusiv energia de repaus')}: ≈ ${gross.round()} kcal',
                                  style: const TextStyle(
                                    color: NutriColors.muted,
                                  ),
                                ),
                              const SizedBox(height: 10),
                              Text(
                                t(
                                  'Logged separately. This does not increase your food target.',
                                  'Külön naplózzuk. Nem növeli az étkezési célodat.',
                                  'Se înregistrează separat. Nu mărește obiectivul alimentar.',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _note,
                      enabled: !_saving,
                      maxLength: 1000,
                      minLines: 2,
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: t(
                          'Note (optional)',
                          'Megjegyzés (nem kötelező)',
                          'Notă (opțional)',
                        ),
                      ),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    FilledButton.icon(
                      key: const Key('save-activity-entry'),
                      onPressed: _saving
                          ? null
                          : () async {
                        if (!_form.currentState!.validate() ||
                            ref.read(hiveCacheProvider).scope != _scope)
                          return;
                        FocusScope.of(context).unfocus();
                        setState(() {
                          _saving = true;
                          _error = null;
                        });
                        try {
                          await ref
                              .read(activityProvider.notifier)
                              .saveEntry(
                            ActivityEntry(
                              id:
                              widget.initial?.id ??
                                  const Uuid().v4(),
                              date: widget.date,
                              activity: widget.activity,
                              minutes: minutes!,
                              weightKg: weight!,
                              note: _note.text.trim(),
                            ),
                          );
                          if (mounted &&
                              ref.read(hiveCacheProvider).scope == _scope)
                            Navigator.pop(context, true);
                        } catch (_) {
                          if (mounted)
                            setState(() {
                              _saving = false;
                              _error = t(
                                'Could not save. Check the duration: a day has at most 1440 minutes.',
                                'Nem sikerült menteni. Ellenőrizd az időt: egy nap legfeljebb 1440 perc.',
                                'Nu s-a putut salva. Verifică durata: o zi are cel mult 1440 minute.',
                              );
                            });
                        }
                      },
                      icon: const Icon(Icons.check_rounded),
                      label: Text(
                        _saving
                            ? t('Saving…', 'Mentés…', 'Se salvează…')
                            : t(
                          'Save session',
                          'Mozgás mentése',
                          'Salvează sesiunea',
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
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

class CustomActivityForm extends ConsumerStatefulWidget {
  final ActivityDefinition? initial;
  const CustomActivityForm({super.key, this.initial});
  @override
  ConsumerState<CustomActivityForm> createState() => _CustomActivityFormState();
}

class _CustomActivityFormState extends ConsumerState<CustomActivityForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(), _rate = TextEditingController();
  late String _mode;
  late final String _scope;
  bool _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _scope = ref.read(hiveCacheProvider).scope;
    _mode = widget.initial?.met == null ? 'manual' : 'met';
    _name.text = widget.initial?.name(ref.read(profileProvider).lang) ?? '';
    final value = widget.initial?.met ?? widget.initial?.activeKcalPerHour;
    _rate.text = value == null ? '' : _number(value);
  }

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;
    String t(String en, String hu, String ro) => _t(lang, en, hu, ro);
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Own activity', 'Saját mozgás', 'Activitate proprie')),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(
                      Icons.bolt_rounded,
                      color: NutriColors.primary,
                      size: 48,
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      key: const Key('custom-activity-name'),
                      controller: _name,
                      enabled: !_saving,
                      maxLength: 180,
                      decoration: InputDecoration(
                        labelText: t('Name', 'Név', 'Nume'),
                      ),
                      validator: (v) => v?.trim().isNotEmpty == true
                          ? null
                          : t(
                        'Enter a name.',
                        'Adj meg egy nevet.',
                        'Introdu un nume.',
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      t(
                        'How do you want to estimate energy?',
                        'Miből számoljuk az energiát?',
                        'Cum estimezi energia?',
                      ),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(
                            t(
                              'Active kcal/hour',
                              'Aktív kcal/óra',
                              'Kcal active/oră',
                            ),
                          ),
                          selected: _mode == 'manual',
                          onSelected: _saving
                              ? null
                              : (_) => setState(() {
                            if (_mode != 'manual') _rate.clear();
                            _mode = 'manual';
                          }),
                        ),
                        ChoiceChip(
                          label: const Text('MET'),
                          selected: _mode == 'met',
                          onSelected: _saving
                              ? null
                              : (_) => setState(() {
                            if (_mode != 'met') _rate.clear();
                            _mode = 'met';
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _mode == 'manual'
                          ? t(
                        'Enter your estimate for 60 minutes of active energy above rest. We scale it by duration, not body weight.',
                        'Adj meg egy becslést 60 perc nyugalom feletti aktív energiájára. Ezt az idővel arányosítjuk, a testsúllyal nem.',
                        'Introdu estimarea energiei active peste repaus pentru 60 minute. Se ajustează după durată, nu după greutate.',
                      )
                          : t(
                        'Use a known MET value. The estimate uses duration and body weight, subtracting 1 MET for rest.',
                        'Ismert MET-értéket adj meg. A becslés az időt és a testsúlyt használja, a nyugalomra 1 MET-et levon.',
                        'Folosește o valoare MET cunoscută. Estimarea utilizează durata și greutatea, scăzând 1 MET pentru repaus.',
                      ),
                      style: const TextStyle(color: NutriColors.muted),
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      key: const Key('custom-activity-rate'),
                      controller: _rate,
                      enabled: !_saving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: _mode == 'met'
                            ? 'MET'
                            : t(
                          'Active energy per hour',
                          'Aktív energia óránként',
                          'Energie activă pe oră',
                        ),
                        suffixText: _mode == 'met' ? 'MET' : 'kcal',
                      ),
                      validator: (v) {
                        final n = DiaryFood.number(v ?? '');
                        return n != null &&
                            n.isFinite &&
                            n >= (_mode == 'met' ? 1 : .01) &&
                            n <= (_mode == 'met' ? 30 : 5000)
                            ? null
                            : t(
                          'Enter a valid positive estimate.',
                          'Érvényes, pozitív becslést adj meg.',
                          'Introdu o estimare pozitivă validă.',
                        );
                      },
                    ),
                    const SizedBox(height: 24),
                    if (_error != null)
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    FilledButton.icon(
                      key: const Key('save-custom-activity'),
                      onPressed: _saving
                          ? null
                          : () async {
                        if (!_form.currentState!.validate() ||
                            ref.read(hiveCacheProvider).scope != _scope)
                          return;
                        setState(() {
                          _saving = true;
                          _error = null;
                        });
                        try {
                          final name = _name.text.trim(),
                              value = DiaryFood.number(_rate.text)!;
                          await ref
                              .read(activityProvider.notifier)
                              .saveDefinition(
                            ActivityDefinition(
                              id:
                              widget.initial?.id ??
                                  const Uuid().v4(),
                              en: name,
                              hu: name,
                              ro: name,
                              category: 'custom',
                              custom: true,
                              met: _mode == 'met' ? value : null,
                              activeKcalPerHour: _mode == 'manual'
                                  ? value
                                  : null,
                            ),
                          );
                          if (mounted &&
                              ref.read(hiveCacheProvider).scope == _scope)
                            Navigator.pop(context, true);
                        } catch (_) {
                          if (mounted)
                            setState(() {
                              _saving = false;
                              _error = t(
                                'Could not save. Try again.',
                                'Nem sikerült menteni. Próbáld újra.',
                                'Nu s-a putut salva. Reîncearcă.',
                              );
                            });
                        }
                      },
                      icon: const Icon(Icons.check_rounded),
                      label: Text(
                        t(
                          'Save activity',
                          'Mozgás mentése',
                          'Salvează activitatea',
                        ),
                      ),
                    ),
                    if (widget.initial != null)
                      TextButton.icon(
                        onPressed: _saving
                            ? null
                            : () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: Text(
                                t(
                                  'Delete your activity?',
                                  'Törlöd a saját mozgást?',
                                  'Ștergi activitatea proprie?',
                                ),
                              ),
                              content: Text(
                                t(
                                  'Previously logged sessions stay in your diary.',
                                  'A korábbi naplóbejegyzések megmaradnak.',
                                  'Sesiunile deja înregistrate rămân în jurnal.',
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: Text(
                                    t('Cancel', 'Mégse', 'Anulează'),
                                  ),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.pop(context, true),
                                  child: Text(
                                    t('Delete', 'Törlés', 'Șterge'),
                                  ),
                                ),
                              ],
                            ),
                          );
                          if (ok != true ||
                              !mounted ||
                              ref.read(hiveCacheProvider).scope != _scope)
                            return;
                          setState(() => _saving = true);
                          try {
                            await ref
                                .read(activityProvider.notifier)
                                .removeDefinition(widget.initial!);
                            if (mounted &&
                                ref.read(hiveCacheProvider).scope ==
                                    _scope)
                              Navigator.pop(context, true);
                          } catch (_) {
                            if (mounted)
                              setState(() {
                                _saving = false;
                                _error = t(
                                  'Could not delete.',
                                  'Nem sikerült törölni.',
                                  'Nu s-a putut șterge.',
                                );
                              });
                          }
                        },
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: Text(
                          t(
                            'Delete activity',
                            'Mozgás törlése',
                            'Șterge activitatea',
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
}
