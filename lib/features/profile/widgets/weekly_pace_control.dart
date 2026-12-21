import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/account_strings.dart';
import '../../../core/ui/app_select_field.dart';

enum WeightGoal { lose, maintain, gain }

class WeeklyPaceControl extends StatelessWidget {
  final String lang;
  final double value;
  final ValueChanged<double>? onChanged;
  final bool goalSelected;
  final bool showPace;
  const WeeklyPaceControl({
    super.key,
    required this.lang,
    required this.value,
    this.onChanged,
    this.goalSelected = true,
    this.showPace = true,
  });
  String _amount(double number) =>
      number.abs().toStringAsFixed(2).replaceAll('.', lang == 'en' ? '.' : ',');
  @override
  Widget build(BuildContext context) {
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    final pace = value.isFinite ? value : 0.0;
    final goal = pace < 0
        ? WeightGoal.lose
        : pace > 0
        ? WeightGoal.gain
        : WeightGoal.maintain;
    final labels = {
      WeightGoal.lose: t('Lose weight', 'Fogyás', 'Slăbire'),
      WeightGoal.maintain: t('Maintain weight', 'Szintentartás', 'Menținere'),
      WeightGoal.gain: t('Gain weight', 'Gyarapodás', 'Creștere în greutate'),
    };
    final paces = <double>{
      if (pace < 0) ...[-.25, -.5, -.75, -1.0] else ...[.25, .5],
      if (pace != 0) pace,
    }.toList()..sort((a, b) => a.abs().compareTo(b.abs()));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSelectField<WeightGoal>(
              key: const Key('choose-goal'),
              lang: lang,
              initialValue: goalSelected ? goal : null,
              decoration: InputDecoration(
                labelText: t('My goal', 'Célom', 'Obiectivul meu'),
              ),
              items: [
                for (final mode in WeightGoal.values)
                  DropdownMenuItem(value: mode, child: Text(labels[mode]!)),
              ],
              onChanged: onChanged == null
                  ? null
                  : (next) {
                if (next == null) return;
                onChanged!(switch (next) {
                  WeightGoal.lose => pace < 0 ? pace : -.5,
                  WeightGoal.maintain => 0,
                  WeightGoal.gain => pace > 0 ? pace : .25,
                });
              },
            ),
            if (showPace && goalSelected && pace != 0) ...[
              const SizedBox(height: 18),
              AppSelectField<double>(
                key: ValueKey('weekly-pace:${pace < 0 ? 'loss' : 'gain'}'),
                lang: lang,
                initialValue: pace,
                decoration: InputDecoration(
                  labelText: t('Weekly pace', 'Heti ütem', 'Ritm săptămânal'),
                ),
                items: [
                  for (final amount in paces)
                    DropdownMenuItem(
                      value: amount,
                      child: Text(
                        '${_amount(amount)} ${t('kg / week', 'kg / hét', 'kg / săptămână')}',
                      ),
                    ),
                ],
                onChanged: onChanged == null
                    ? null
                    : (next) {
                  if (next != null) onChanged!(next);
                },
              ),
            ],
            const SizedBox(height: 14),
            Text(
              !goalSelected
                  ? t(
                'Choose whether to lose, maintain or gain weight.',
                'Válaszd ki, hogy fogyni, szinten tartani vagy gyarapodni szeretnél.',
                'Alege dacă dorești să slăbești, să menții sau să crești în greutate.',
              )
                  : !showPace && pace != 0
                  ? t(
                'Your pace will be estimated from the target weight and chosen date.',
                'Az ütemet a célsúly és a választott időpont alapján becsüljük.',
                'Ritmul va fi estimat din greutatea țintă și data aleasă.',
              )
                  : pace == 0
                  ? t(
                'Your daily target is calculated to maintain your current weight.',
                'A napi keret a jelenlegi testsúlyod megtartásához igazodik.',
                'Ținta zilnică este calculată pentru menținerea greutății actuale.',
              )
                  : pace < 0
                  ? t(
                'Lose about ${_amount(pace)} kg per week.',
                'Heti ${_amount(pace)} kg fogyás.',
                'Slăbire cu aproximativ ${_amount(pace)} kg pe săptămână.',
              )
                  : t(
                'Gain about ${_amount(pace)} kg per week.',
                'Heti ${_amount(pace)} kg gyarapodás.',
                'Creștere cu aproximativ ${_amount(pace)} kg pe săptămână.',
              ),
            ),
            if (showPace && goalSelected && pace != 0) ...[
              const SizedBox(height: 8),
              Text(
                t(
                  'This is your requested pace. The target preview shows the estimate after calorie limits.',
                  'Ez a kért ütem. A célok előnézete a kalóriakorlátok utáni becslést mutatja.',
                  'Acesta este ritmul dorit. Previzualizarea arată estimarea după aplicarea limitelor calorice.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
