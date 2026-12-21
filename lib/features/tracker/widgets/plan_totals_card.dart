import 'package:material_ui/material_ui.dart';
import '../../../core/l10n/account_strings.dart';
import '../../../data/models/models.dart';

class PlanTotalsCard extends StatelessWidget {
  final List<DailyLogEntry> entries;
  final UserProfile profile;
  const PlanTotalsCard({
    super.key,
    required this.entries,
    required this.profile,
  });

  @override
  Widget build(BuildContext context) {
    String t(String en, String hu, String ro) =>
        accountText(profile.lang, en, hu, ro);
    final sum = entries.fold<NutritionValues>(
      NutritionValues.zero,
          (s, e) =>
      s + NutritionValues(e.calories.toDouble(), e.protein, e.carbs, e.fat),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t(
                'Full diary vs daily targets',
                'Teljes napló és napi célok',
                'Jurnal complet și obiective zilnice',
              ),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              t(
                'Eaten + planned. These totals use the actual portions below.',
                'Elfogyasztott + tervezett. Az alábbi adagok tényleges összege.',
                'Consumat + planificat. Totalurile folosesc porțiile efective de mai jos.',
              ),
            ),
            const SizedBox(height: 12),
            for (final (label, actual, target, unit) in [
              (
              t('Energy', 'Energia', 'Energie'),
              sum.kcal,
              profile.targetKcal,
              'kcal',
              ),
              (
              t('Protein', 'Fehérje', 'Proteine'),
              sum.protein,
              profile.targetProtein,
              'g',
              ),
              (
              t('Carbs', 'Szénhidrát', 'Carbohidrați'),
              sum.carbs,
              profile.targetCarbs,
              'g',
              ),
              (t('Fat', 'Zsír', 'Grăsimi'), sum.fat, profile.targetFat, 'g'),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${actual.toStringAsFixed(unit == 'g' ? 1 : 0)} / $target $unit'
                          '  (${actual - target >= 0 ? '+' : ''}${(actual - target).toStringAsFixed(unit == 'g' ? 1 : 0)})',
                    ),
                  ],
                ),
              ),
            Text(
              t(
                'Estimates based on the saved nutrient values and selected portions.',
                'Becslés a mentett tápértékek és a választott adagok alapján.',
                'Estimări pe baza valorilor salvate și a porțiilor alese.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
