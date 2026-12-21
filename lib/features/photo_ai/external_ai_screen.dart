import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';
import '../../core/config/app_config.dart';
import '../../core/l10n/account_strings.dart';
import '../../core/l10n/external_ai_strings.dart';
import '../../core/ui/app_theme.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/external_meal.dart';
import '../../data/models/models.dart';
import '../../data/services/external_meal_links.dart';
import '../products/product_forms.dart';

final externalAiLauncherProvider = Provider<Future<bool> Function(Uri)>(
      (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

class ExternalAiScreen extends ConsumerStatefulWidget {
  final String? date;
  final String initialSlot;
  final DailyLogEntry? replacing;
  final ExternalMeal? initialMeal;
  const ExternalAiScreen({
    super.key,
    this.date,
    this.initialSlot = 'snack',
    this.replacing,
    this.initialMeal,
  });
  @override
  ConsumerState<ExternalAiScreen> createState() => _ExternalAiScreenState();
}

class _ExternalAiScreenState extends ConsumerState<ExternalAiScreen> {
  final _paste = TextEditingController();
  final _form = GlobalKey<FormState>();
  final _reviewKey = GlobalKey();
  final _name = TextEditingController();
  final _values = [for (var i = 0; i < 5; i++) TextEditingController()];
  late final String _scope, _entryId;
  late final ExternalMealInbox _inbox;
  late String _date, _slot;
  late final bool Function(ExternalMeal) _receiver;
  ExternalMeal? _meal;
  bool _saving = false, _saved = false, _copying = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scope = ref.read(hiveCacheProvider).scope;
    _entryId = widget.replacing?.id ?? const Uuid().v4();
    _date =
        widget.date ??
            widget.initialMeal?.date ??
            ref.read(selectedDateProvider);
    _slot = widget.date != null
        ? widget.initialSlot
        : widget.initialMeal?.slot ?? widget.initialSlot;
    if (!ExternalMeal.slots.contains(_slot)) _slot = 'snack';
    _receiver = (meal) {
      if (!mounted ||
          ModalRoute.of(context)?.isCurrent != true ||
          ref.read(hiveCacheProvider).scope != _scope ||
          _saving ||
          _saved)
        return false;
      setState(() => _apply(meal));
      _scrollReview();
      return true;
    };
    _inbox = ref.read(externalMealInboxProvider);
    _inbox.receive = _receiver;
    if (widget.initialMeal != null) {
      _apply(widget.initialMeal!);
      _scrollReview();
    }
  }

  void _apply(ExternalMeal meal) {
    _meal = meal;
    _name.text = meal.name;
    final numbers = [meal.kcal, meal.protein, meal.carbs, meal.fat, meal.fiber];
    for (var i = 0; i < 5; i++) _values[i].text = '${numbers[i]}';
    // The open diary context takes priority over an imported AI-generated date.
    _error = null;
  }

  void _scrollReview() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final ctx = _reviewKey.currentContext;
    if (mounted && ctx != null)
      Scrollable.ensureVisible(
        ctx,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
      );
  });
  @override
  void dispose() {
    if (identical(_inbox.receive, _receiver)) _inbox.receive = null;
    for (final c in [_paste, _name, ..._values]) c.dispose();
    super.dispose();
  }

  Future<void> _copy(String lang) async {
    if (_copying) return;
    setState(() => _copying = true);
    try {
      await Clipboard.setData(
        ClipboardData(
          text: externalAiPrompt(
            lang,
            date: _date,
            slot: _slot,
            bridge: AppConfig.externalMealBaseUrl,
          ),
        ),
      );
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              accountText(
                lang,
                'Prompt copied. Attach your photo in the AI chat.',
                'Prompt másolva. A fotót az AI-csevegésben csatold.',
                'Prompt copiat. Atașează fotografia în conversația AI.',
              ),
            ),
          ),
        );
    } catch (_) {
      if (mounted) setState(() => _error = 'clipboard');
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  void _import() {
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      final meal = ExternalMeal.fromText(
        _paste.text,
        bridge: AppConfig.externalMealBaseUrl,
      );
      setState(() => _apply(meal));
      _scrollReview();
    } on FormatException catch (e) {
      setState(() => _error = e.message == 'no_food' ? 'no_food' : 'invalid');
    }
  }

  Future<void> _save() async {
    if (_saving || _saved || !_form.currentState!.validate()) return;
    if (ref.read(hiveCacheProvider).scope != _scope) {
      setState(() => _error = 'account');
      final lang = ref.read(profileProvider).lang;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accountText(
              lang,
              'Your account changed. Reopen this meal from the diary.',
              'Megváltozott a fiók. Nyisd meg újra az étkezést a naplóból.',
              'Contul s-a schimbat. Redeschide masa din jurnal.',
            ),
          ),
        ),
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final numbers = _values.map((c) => int.parse(c.text.trim())).toList();
      final entry = DailyLogEntry(
        id: _entryId,
        logDate: _date,
        mealSlot: _slot,
        source: 'manual',
        title: _name.text.trim(),
        calories: numbers[0],
        protein: numbers[1].toDouble(),
        carbs: numbers[2].toDouble(),
        fat: numbers[3].toDouble(),
        fiber: numbers[4].toDouble(),
        consumed: true,
      );
      final logs = ref.read(dailyLogsProvider.notifier);
      if (widget.replacing == null) {
        await logs.addEntry(entry);
      } else {
        await logs.replaceEntry(entry.id, entry);
      }
      if (!mounted || ref.read(hiveCacheProvider).scope != _scope) return;
      _saved = true;
      Navigator.pop(context, true);
    } catch (_) {
      if (mounted) setState(() => _error = 'save');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    final labels = [
      'kcal',
      t('Protein (g)', 'Fehérje (g)', 'Proteine (g)'),
      t('Carbs (g)', 'Szénhidrát (g)', 'Carbohidrați (g)'),
      t('Fat (g)', 'Zsír (g)', 'Grăsimi (g)'),
      t('Fiber (g)', 'Rost (g)', 'Fibre (g)'),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          t(
            'Your AI, your meal',
            'Saját AI, saját étkezés',
            'AI-ul tău, masa ta',
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              t(
                'Estimate with your own AI chat',
                'Becslés a saját AI-csevegéseddel',
                'Estimează cu propriul chat AI',
              ),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              t(
                'Copy the instructions, open an image-capable AI chat and attach your meal photo there. Paste its result here, or tap its NutriTrack link. Review and save the estimate.',
                'Másold ki az utasítást, nyiss meg egy képet értelmező AI-csevegést, és ott csatold az ételfotót. A választ illeszd be ide, vagy nyisd meg a NutriTrack-hivatkozását. Ellenőrizd a becslést, majd mentsd el.',
                'Copiază instrucțiunile, deschide un chat AI care acceptă imagini și atașează acolo fotografia mesei. Lipește rezultatul aici sau apasă linkul NutriTrack. Verifică estimarea și salvează.',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              t(
                'This manual import uses no NutriTrack AI requests. The external service has its own limits and terms. Your photo is shared only when you attach it there.',
                'Ez a kézi import nem fogyasztja a NutriTrack AI-keretét. A külső szolgáltatás saját korlátai és feltételei érvényesek. A fotót te csatolod a kiválasztott szolgáltatásban.',
                'Importul manual nu consumă cereri AI NutriTrack. Serviciul extern are propriile limite și condiții. Tu alegi să atașezi fotografia acolo.',
              ),
              style: const TextStyle(color: NutriColors.muted),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('copy-external-prompt'),
              onPressed: _copying ? null : () => _copy(lang),
              icon: const Icon(Icons.copy_rounded),
              label: Text(
                t(
                  '1. Copy instructions',
                  '1. Utasítás másolása',
                  '1. Copiază instrucțiunile',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final service in {
                  'ChatGPT': 'https://chatgpt.com/',
                  'Claude': 'https://claude.ai/',
                  'Gemini': 'https://gemini.google.com/',
                }.entries)
                  OutlinedButton(
                    key: ValueKey('open-external:${service.key}'),
                    onPressed: () async {
                      try {
                        if (!await ref.read(externalAiLauncherProvider)(
                          Uri.parse(service.value),
                        ) &&
                            mounted)
                          setState(() => _error = 'open');
                      } catch (_) {
                        if (mounted) setState(() => _error = 'open');
                      }
                    },
                    child: Text(service.key),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            ExpansionTile(
              title: Text(
                t(
                  'See instructions',
                  'Utasítás megtekintése',
                  'Vezi instrucțiunile',
                ),
              ),
              tilePadding: EdgeInsets.zero,
              children: [
                SelectableText(
                  externalAiPrompt(
                    lang,
                    date: _date,
                    slot: _slot,
                    bridge: AppConfig.externalMealBaseUrl,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('external-result'),
              controller: _paste,
              minLines: 3,
              maxLines: 7,
              maxLength: 20000,
              enabled: !_saving,
              decoration: InputDecoration(
                labelText: t(
                  '2. Paste AI reply, JSON or link',
                  '2. AI-válasz, JSON vagy hivatkozás beillesztése',
                  '2. Lipește răspunsul AI, JSON sau linkul',
                ),
                alignLabelWithHint: true,
              ),
            ),
            OutlinedButton.icon(
              key: const Key('import-external-meal'),
              onPressed: _saving ? null : _import,
              icon: const Icon(Icons.download_rounded),
              label: Text(
                t(
                  'Review estimate',
                  'Becslés ellenőrzése',
                  'Verifică estimarea',
                ),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(switch (_error) {
                  'no_food' => t(
                    'The AI did not detect food.',
                    'Az AI nem talált ételt a képen.',
                    'AI-ul nu a detectat mâncare.',
                  ),
                  'invalid' => t(
                    'This result cannot be imported. Paste the complete JSON block or the NutriTrack link. Nothing was saved.',
                    'Ez a válasz nem importálható. Másold be a teljes JSON-blokkot vagy a NutriTrack-hivatkozást. Semmit nem mentettünk.',
                    'Rezultatul nu poate fi importat. Lipește blocul JSON complet sau linkul NutriTrack. Nu s-a salvat nimic.',
                  ),
                  'account' => t(
                    'Your account changed. Reopen this meal from the diary.',
                    'Megváltozott a fiók. Nyisd meg újra az étkezést a naplóból.',
                    'Contul s-a schimbat. Redeschide masa din jurnal.',
                  ),
                  'open' => t(
                    'Open the AI service in your browser and paste the copied instructions.',
                    'Nyisd meg az AI szolgáltatást a böngészőben, és illeszd be a másolt utasítást.',
                    'Deschide serviciul AI în browser și lipește instrucțiunile copiate.',
                  ),
                  _ => t(
                    'The action failed. Try again.',
                    'A művelet nem sikerült. Próbáld újra.',
                    'Acțiunea a eșuat. Încearcă din nou.',
                  ),
                }, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            if (_meal != null)
              Form(
                key: _form,
                child: Column(
                  key: _reviewKey,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Divider(height: 32),
                    Text(
                      t(
                        '3. Check and edit',
                        '3. Ellenőrzés és módosítás',
                        '3. Verifică și modifică',
                      ),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$_date · ${t('Meal total', 'Az egész étkezés értékei', 'Valorile întregii mese')}',
                    ),
                    const SizedBox(height: 12),
                    MealSlotField(
                      lang: lang,
                      value: _slot,
                      onChanged: (value) {
                        if (!_saving) setState(() => _slot = value);
                      },
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      key: const Key('external-name'),
                      controller: _name,
                      enabled: !_saving,
                      maxLength: 60,
                      decoration: InputDecoration(
                        labelText: t(
                          'Meal name',
                          'Étkezés neve',
                          'Numele mesei',
                        ),
                      ),
                      validator: (v) =>
                      v == null || v.trim().isEmpty || v.runes.length > 60
                          ? t(
                        'Enter a short name.',
                        'Adj meg egy rövid nevet.',
                        'Introdu un nume scurt.',
                      )
                          : null,
                    ),
                    for (var i = 0; i < 5; i++)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: TextFormField(
                          key: ValueKey('external-value:$i'),
                          controller: _values[i],
                          enabled: !_saving,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(labelText: labels[i]),
                          validator: (v) {
                            final n =
                            RegExp(r'^\d{1,5}$').hasMatch(v?.trim() ?? '')
                                ? int.tryParse(v!.trim())
                                : null;
                            return n == null ||
                                n < 0 ||
                                n >
                                    (i == 0
                                        ? 20000
                                        : i == 4
                                        ? 1000
                                        : 3000)
                                ? t(
                              'Enter a valid whole number.',
                              'Adj meg érvényes egész számot.',
                              'Introdu un număr întreg valid.',
                            )
                                : null;
                          },
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      '${t('AI confidence', 'Az AI bizonyossága', 'Încrederea AI')}: ${switch (_meal!.confidence) {
                        'low' => t('low', 'alacsony', 'scăzută'),
                        'high' => t('high', 'magas', 'ridicată'),
                        _ => t('medium', 'közepes', 'medie'),
                      }}',
                    ),
                    if (_meal!.assumptions.isNotEmpty) Text(_meal!.assumptions),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      key: const Key('save-external-meal'),
                      onPressed: _saving || _saved ? null : _save,
                      icon: const Icon(Icons.check_rounded),
                      label: Text(
                        _saving
                            ? t('Saving…', 'Mentés…', 'Se salvează…')
                            : t(
                          'Save to diary',
                          'Mentés a naplóba',
                          'Salvează în jurnal',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
