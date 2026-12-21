import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/account_strings.dart';
import '../../core/ui/app_select_field.dart';
import '../../core/utils/profile_targets.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/models.dart';
import 'widgets/nutrition_summary.dart';

class DailyTargetsScreen extends ConsumerStatefulWidget {
  const DailyTargetsScreen({super.key});
  @override
  ConsumerState<DailyTargetsScreen> createState() => _DailyTargetsScreenState();
}

class _DailyTargetsScreenState extends ConsumerState<DailyTargetsScreen> {
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  late final String _scope;
  bool _manual = false, _saving = false;
  String? _error;

  String t(String en, String hu, String ro) =>
      accountText(ref.read(profileProvider).lang, en, hu, ro);

  @override
  void initState() {
    super.initState();
    _scope = ref.read(hiveCacheProvider).scope;
    final p = ref.read(profileProvider);
    _manual = p.useManualTargets;
    final calc = ProfileTargets.calculated(p);
    _protein.text = '${p.manualProtein ?? calc.protein}';
    _carbs.text = '${p.manualCarbs ?? calc.carbs}';
    _fat.text = '${p.manualFat ?? calc.fat}';
  }

  @override
  void dispose() {
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    super.dispose();
  }

  UserProfile? _draft(UserProfile p) {
    if (!_manual) return p.copyWith(useManualTargets: false);
    final values = [
      _protein,
      _carbs,
      _fat,
    ].map((c) => int.tryParse(c.text.trim())).toList();
    if (values.any((v) => v == null)) return null;
    final next = p.copyWith(
      useManualTargets: true,
      manualProtein: values[0],
      manualCarbs: values[1],
      manualFat: values[2],
    );
    try {
      ProfileTargets.calculate(next);
    } on ArgumentError {
      return null;
    }
    return next;
  }

  Future<void> _save() async {
    if (_saving || ref.read(hiveCacheProvider).scope != _scope) return;
    final next = _draft(ref.read(profileProvider));
    if (next == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(profileProvider.notifier).update(next);
      if (mounted && ref.read(hiveCacheProvider).scope == _scope) {
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted)
        setState(
              () => _error = t(
            'Could not save your targets. Try again.',
            'A célok mentése nem sikerült. Próbáld újra.',
            'Obiectivele nu au putut fi salvate. Încearcă din nou.',
          ),
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(profileProvider);
    final automatic = ProfileTargets.calculated(p);
    final draft = _draft(p);
    final gramValues = [
      _protein,
      _carbs,
      _fat,
    ].map((c) => int.tryParse(c.text.trim())).toList();
    final energy = gramValues.any((v) => v == null)
        ? null
        : gramValues[0]! * 4 + gramValues[1]! * 4 + gramValues[2]! * 9;
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Daily targets', 'Napi célok', 'Obiective zilnice')),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              t(
                'Protein, carbohydrates and fat supply energy. Choose the app calculation or save your own daily gram targets.',
                'A fehérje, a szénhidrát és a zsír energiát ad. Használd az app számítását, vagy ments saját napi grammcélokat.',
                'Proteinele, carbohidrații și grăsimile furnizează energie. Alege calculul aplicației sau salvează propriile ținte zilnice în grame.',
              ),
            ),
            const SizedBox(height: 16),
            AppChoiceGroup<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(t('Calculated', 'Számított', 'Calculate')),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(t('My targets', 'Saját célok', 'Țintele mele')),
                ),
              ],
              selected: {_manual},
              onSelectionChanged: _saving
                  ? null
                  : (s) => setState(() => _manual = s.first),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  '${t('App calculation', 'Az app számítása', 'Calculul aplicației')}: '
                      '${automatic.kcal} kcal\n'
                      '${t('Protein', 'Fehérje', 'Proteine')}: ${automatic.protein} g · '
                      '${t('Carbs', 'Szénhidrát', 'Carbohidrați')}: ${automatic.carbs} g · '
                      '${t('Fat', 'Zsír', 'Grăsimi')}: ${automatic.fat} g',
                ),
              ),
            ),
            if (_manual) ...[
              const SizedBox(height: 16),
              for (final (label, controller) in [
                (
                t('Protein (g/day)', 'Fehérje (g/nap)', 'Proteine (g/zi)'),
                _protein,
                ),
                (
                t(
                  'Carbohydrates (g/day)',
                  'Szénhidrát (g/nap)',
                  'Carbohidrați (g/zi)',
                ),
                _carbs,
                ),
                (t('Fat (g/day)', 'Zsír (g/nap)', 'Grăsimi (g/zi)'), _fat),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: TextField(
                    controller: controller,
                    enabled: !_saving,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    decoration: InputDecoration(labelText: label),
                    onChanged: (_) => setState(() => _error = null),
                  ),
                ),
              Text(
                '${t('Energy from these grams', 'Ezekből a grammokból számolt energia', 'Energia din aceste grame')}: ${energy ?? '—'} kcal',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                t(
                  '4 kcal/g protein + 4 kcal/g carbs + 9 kcal/g fat. The calorie target follows your grams; the estimated weekly pace may change.',
                  '4 kcal/g fehérje + 4 kcal/g szénhidrát + 9 kcal/g zsír. A kalóriacél a grammokhoz igazodik; a becsült heti ütem változhat.',
                  '4 kcal/g proteine + 4 kcal/g carbohidrați + 9 kcal/g grăsimi. Obiectivul caloric urmează gramele; ritmul săptămânal estimat se poate schimba.',
                ),
              ),
              if (draft == null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    t(
                      'Use whole grams from 0 to 2000 per field. App energy limits: ${p.gender == 'female' ? 1200 : 1500}–8000 kcal/day.',
                      'Mezőnként 0–2000 egész gramm adható meg. Az app energiakorlátja: ${p.gender == 'female' ? 1200 : 1500}–8000 kcal/nap.',
                      'Introdu 0–2000 grame întregi pe câmp. Limita energetică a aplicației: ${p.gender == 'female' ? 1200 : 1500}–8000 kcal/zi.',
                    ),
                  ),
                ),
              TextButton.icon(
                onPressed: _saving
                    ? null
                    : () => setState(() {
                  _protein.text = '${automatic.protein}';
                  _carbs.text = '${automatic.carbs}';
                  _fat.text = '${automatic.fat}';
                }),
                icon: const Icon(Icons.restart_alt),
                label: Text(
                  t(
                    'Copy calculated grams',
                    'Számított grammok átvétele',
                    'Preia gramele calculate',
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (draft != null) NutritionSummary(profile: draft),
            const SizedBox(height: 12),
            Text(
              t(
                'New plans use the active targets and include your saved recipes. Existing diary entries keep their recorded values. Exact targets may be impossible with the available recipes; compare the plan totals.',
                'Az új tervek az aktív célokat használják, a saját receptjeiddel együtt. A naplóban már rögzített ételek értékei megmaradnak. A meglévő receptekből nem mindig érhető el pontosan a cél; ellenőrizd a terv összegét.',
                'Planurile noi folosesc țintele active și includ rețetele tale salvate. Intrările existente își păstrează valorile. Rețetele disponibile pot să nu permită atingerea exactă a țintelor; verifică totalurile planului.',
              ),
            ),
            if (_error != null) Text(_error!),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: draft == null || _saving ? null : _save,
              icon: const Icon(Icons.check),
              label: Text(
                _saving
                    ? t('Saving…', 'Mentés…', 'Se salvează…')
                    : t(
                  'Save daily targets',
                  'Napi célok mentése',
                  'Salvează obiectivele zilnice',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
