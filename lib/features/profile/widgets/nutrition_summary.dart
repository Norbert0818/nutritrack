import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../../data/models/models.dart';
import '../../../core/utils/macro_calc.dart';
import '../../../core/utils/profile_targets.dart';
import '../../../core/utils/nutrition_references.dart';

class NutritionSummary extends StatelessWidget {
  final UserProfile profile;
  final bool compact;
  const NutritionSummary({
    super.key,
    required this.profile,
    this.compact = false,
  });
  String t(String en, String hu, String ro) => profile.lang == 'hu'
      ? hu
      : profile.lang == 'ro'
      ? ro
      : en;
  String _activity(String key) => switch (key) {
    'sedentary' => t('Mostly sitting', 'Ülő életmód', 'Sedentar'),
    'light' => t('Light activity', 'Könnyű aktivitás', 'Activitate ușoară'),
    'moderate' => t(
      'Moderate activity',
      'Közepes aktivitás',
      'Activitate moderată',
    ),
    'active' => t('High activity', 'Magas aktivitás', 'Activitate ridicată'),
    _ => t(
      'Athlete / very high',
      'Sportoló / nagyon magas',
      'Sportiv / foarte ridicată',
    ),
  };
  @override
  Widget build(BuildContext context) {
    MacroTargets calc;
    try {
      calc = ProfileTargets.calculate(profile);
    } on ArgumentError {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            t(
              'Edit your profile to calculate adult nutrition targets.',
              'A felnőtt tápanyagcélok kiszámításához javítsd a profil adatait.',
              'Editează profilul pentru a calcula obiectivele pentru adulți.',
            ),
          ),
        ),
      );
    }
    final isKatch = calc.equation == 'katch_mcardle';
    final equation = isKatch ? 'Katch–McArdle' : 'Mifflin–St Jeor';
    final delta = calc.dailyDeficitKcal;
    final paceLimited = calc.adjustments.any(
          (reason) => reason != 'protein_reference_unmet',
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!compact) ...[
              Text(
                t(
                  'Daily food target',
                  'Napi étrendi cél',
                  'Obiectiv caloric zilnic',
                ),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                '${calc.kcal} kcal / ${t('day', 'nap', 'zi')}',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF22C55E),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${t('Protein', 'Fehérje', 'Proteine')}: ${calc.protein} g • '
                    '${t('Carbs', 'Szénhidrát', 'Carbohidrați')}: ${calc.carbs} g • '
                    '${t('Fat', 'Zsír', 'Grăsimi')}: ${calc.fat} g',
              ),
              const Divider(height: 24),
            ],
            Text(
              '${t('Calculation', 'Számítás', 'Calcul')}: $equation',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (isKatch)
              Text(
                '${t('Body fat', 'Testzsír', 'Grăsime corporală')}: ${profile.bodyFatPercent}% • '
                    '${t('Fat-free mass', 'Zsírmentes testtömeg', 'Masă fără grăsime')}: ${calc.fatFreeMassKg!.toStringAsFixed(1)} kg',
              ),
            Text(
              '${t('Resting energy estimate (BMR)', 'Becsült nyugalmi energiaigény (BMR)', 'Energie estimată în repaus (BMR)')}: ${calc.restingKcal.round()} kcal',
            ),
            Text(
              '${t('Maintenance estimate (TDEE)', 'Becsült szintentartó keret (TDEE)', 'Necesar estimat pentru menținere (TDEE)')}: ${calc.maintenanceKcal.round()} kcal',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (!compact)
              Text(
                '${t('Per week', 'Hetente', 'Pe săptămână')}: ${(calc.maintenanceKcal * 7).round()} kcal',
              ),
            const SizedBox(height: 6),
            Text(
              delta.abs() <= .5
                  ? t(
                'Applied target: maintenance',
                'Alkalmazott cél: szintentartás',
                'Obiectiv aplicat: menținere',
              )
                  : '${delta > 0 ? t('Daily deficit', 'Napi deficit', 'Deficit zilnic') : t('Daily surplus', 'Napi többlet', 'Surplus zilnic')}: ${delta.abs().round()} kcal',
            ),
            if (!compact && profile.targetWeightKg == null)
              Text(
                t(
                  'No target weight set; no goal date is estimated.',
                  'Nincs megadott célsúly; céldátumot nem becslünk.',
                  'Nu este setată o greutate țintă; nu se estimează o dată țintă.',
                ),
              ),
            if (profile.paceKgPerWeek != 0) ...[
              Text(
                '${t('Requested pace', 'Kért ütem', 'Ritm cerut')}: ${profile.paceKgPerWeek.toStringAsFixed(2)} kg / ${t('week', 'hét', 'săptămână')}',
              ),
              Text(
                '${t('Approximate pace at the applied target', 'Az alkalmazott keret becsült üteme', 'Ritm aproximativ la obiectivul aplicat')}: '
                    '${calc.effectivePaceKgPerWeek.toStringAsFixed(2)} kg / ${t('week', 'hét', 'săptămână')}',
              ),
              if (!compact && calc.estimatedGoalDate != null)
                Text(
                  '${t('Indicative goal date', 'Tájékoztató céldátum', 'Dată orientativă')}: ${DateFormat('yyyy-MM-dd').format(calc.estimatedGoalDate!)}',
                ),
            ],
            if (paceLimited) ...[
              const SizedBox(height: 6),
              Text(
                calc.adjustments.contains('underweight_goal')
                    ? t(
                  'Automatic weight loss is disabled for an underweight current or target BMI.',
                  'Alacsony jelenlegi vagy cél-BMI esetén az automatikus fogyási deficit kikapcsol.',
                  'Slăbirea automată este dezactivată când IMC-ul actual sau țintă este prea mic.',
                )
                    : calc.adjustments.contains('deficit_limited')
                    ? t(
                  'The app limits the deficit to 25% of estimated maintenance. The requested pace is reduced.',
                  'Az app a szintentartó becslés 25%-ában korlátozza a deficitet, ezért visszaveszi a kért ütemet.',
                  'Aplicația limitează deficitul la 25% din necesarul estimat pentru menținere, reducând ritmul cerut.',
                )
                    : t(
                  'The requested pace was limited. The figures above show the applied target.',
                  'A kért ütem korlátozott. Fent a ténylegesen alkalmazott keret látható.',
                  'Ritmul cerut a fost limitat. Mai sus este obiectivul aplicat.',
                ),
                style: const TextStyle(color: Colors.amber),
              ),
            ],
            if (calc.adjustments.contains('protein_reference_unmet'))
              Text(
                t(
                  'This target cannot cover the protein reference within the balanced allocation.',
                  'Ebben a keretben a kiegyensúlyozott felosztás nem fedezi a fehérje-referenciaértéket.',
                  'Acest obiectiv nu acoperă referința de proteine în distribuția echilibrată.',
                ),
              ),
            if (!compact) ...[
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                  t(
                    'Maintenance by activity',
                    'Szintentartó keret aktivitásonként',
                    'Menținere în funcție de activitate',
                  ),
                ),
                children: [
                  for (final entry
                  in MacroCalculator.activityMultipliers.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${_activity(entry.key)}${entry.key == profile.activityLevel ? ' ✓' : ''}',
                            ),
                          ),
                          Text(
                            '${(calc.restingKcal * entry.value).round()} kcal',
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const Divider(height: 24),
              Text(
                t(
                  'Population references',
                  'Népességi referenciaértékek',
                  'Valori de referință pentru populație',
                ),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                '${t('Fibre', 'Rost', 'Fibre')}: ${NutritionReferences.fiberGrams} g / ${t('day', 'nap', 'zi')}',
              ),
              Text(
                '${t('Iron', 'Vas', 'Fier')}: ${NutritionReferences.ironMg(profile.gender, postmenopausal: profile.postmenopausal)} mg / ${t('day', 'nap', 'zi')}',
              ),
              Text(
                '${t('Total water (food + drinks)', 'Összes víz (étel + ital)', 'Apă totală (alimente + băuturi)')}: '
                    '${(NutritionReferences.totalWaterMl(profile.gender) / 1000).toStringAsFixed(1)} L',
              ),
              const SizedBox(height: 6),
              Text(
                t(
                  'These are reference values, not measured fibre or iron intake from your meals.',
                  'Ezek referenciaértékek; az elfogyasztott rost és vas mennyiségét még nem méri az app.',
                  'Acestea sunt referințe; aplicația nu măsoară încă aportul de fibre și fier.',
                ),
              ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                  t(
                    'Calculation and sources',
                    'Számítás és források',
                    'Calcul și surse',
                  ),
                ),
                children: [
                  Text(
                    t(
                      'With body fat: Katch–McArdle, 370 + 21.6 × fat-free mass. Otherwise: Mifflin–St Jeor. '
                          'Both are estimates; a body-fat entry does not guarantee better accuracy. '
                          'Activity factors, macro distribution and pace limits are app planning choices. '
                          'Beverage goals are editable estimates; EFSA total water also includes food. For healthy adults.',
                      'Testzsírral: Katch–McArdle, 370 + 21,6 × zsírmentes testtömeg. Egyébként: Mifflin–St Jeor. '
                          'Mindkettő becslés; a testzsír megadása nem garantál nagyobb pontosságot. '
                          'Az aktivitási szorzók, a makrófelosztás és az ütemkorlát az app tervezési döntései. '
                          'Az ivási cél állítható becslés; az EFSA teljes vízreferenciája az ételt is tartalmazza. Egészséges felnőttekre.',
                      'Cu procent de grăsime: Katch–McArdle, 370 + 21,6 × masa fără grăsime. Altfel: Mifflin–St Jeor. '
                          'Ambele sunt estimări; procentul de grăsime nu garantează precizie mai bună. '
                          'Factorii de activitate, distribuția macro și limitele de ritm sunt alegeri ale aplicației. '
                          'Ținta pentru băuturi este editabilă; apa totală EFSA include alimentele. Pentru adulți sănătoși.',
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final source in NutritionReferences.sources.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SelectableText('${source.key}\n${source.value}'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
