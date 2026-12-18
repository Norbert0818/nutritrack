import '../../../core/ui/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../../data/models/models.dart';
import '../../../core/utils/macro_calc.dart';
import '../../../core/utils/profile_targets.dart';

class NutritionSummary extends StatelessWidget {
  final UserProfile profile;
  final bool compact;
  final VoidCallback? onEditGoal;
  const NutritionSummary({
    super.key,
    required this.profile,
    this.compact = false,
    this.onEditGoal,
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
    final inactiveTarget =
        profile.paceKgPerWeek == 0 &&
            profile.targetWeightKg != null &&
            (profile.targetWeightKg! - profile.weightKg).abs() > .1;
    final paceLimited = calc.adjustments.any(
          (reason) => reason != 'protein_reference_unmet',
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              profile.paceKgPerWeek < 0
                  ? t('Goal: lose weight', 'Cél: fogyás', 'Obiectiv: slăbire')
                  : profile.paceKgPerWeek > 0
                  ? t(
                'Goal: gain weight',
                'Cél: gyarapodás',
                'Obiectiv: creștere în greutate',
              )
                  : t(
                'Goal: maintain current weight',
                'Cél: jelenlegi testsúly megtartása',
                'Obiectiv: menținerea greutății actuale',
              ),
              key: const Key('active-nutrition-goal'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            if (inactiveTarget) ...[
              Text(
                t(
                  'Saved target: ${profile.targetWeightKg} kg. Maintenance is active, so this budget maintains your current weight. To change weight, choose a goal and weekly pace.',
                  'Mentett célsúly: ${profile.targetWeightKg} kg. Most szintentartás aktív, ezért a keret a jelenlegi testsúly megtartásához tartozik. Fogyáshoz vagy gyarapodáshoz válassz célt és heti ütemet.',
                  'Țintă salvată: ${profile.targetWeightKg} kg. Menținerea este activă, deci bugetul păstrează greutatea actuală. Pentru schimbare, alege un obiectiv și ritmul săptămânal.',
                ),
                key: const Key('inactive-target-warning'),
              ),
              if (onEditGoal != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: OutlinedButton.icon(
                    key: const Key('fix-weight-goal'),
                    onPressed: onEditGoal,
                    icon: const Icon(Icons.tune_rounded),
                    label: Text(
                      profile.targetWeightKg! < profile.weightKg
                          ? t(
                        'Set a weight-loss goal',
                        'Fogyási cél beállítása',
                        'Setează obiectivul de slăbire',
                      )
                          : t(
                        'Set a weight-gain goal',
                        'Gyarapodási cél beállítása',
                        'Setează creșterea în greutate',
                      ),
                    ),
                  ),
                ),
              const Divider(height: 24),
            ],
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
                  color: NutriColors.primary,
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
                key: const PageStorageKey('nutrition-activity-table'),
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
            ],
          ],
        ),
      ),
    );
  }
}
