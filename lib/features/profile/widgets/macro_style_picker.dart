import 'package:material_ui/material_ui.dart';
import '../../../core/l10n/account_strings.dart';
import '../../../core/ui/app_theme.dart';

/// Inline choices keep the explanation and both options above system controls.
class MacroStylePicker extends StatelessWidget {
  final String lang, value;
  final ValueChanged<String>? onChanged;
  const MacroStylePicker({
    super.key,
    required this.lang,
    required this.value,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t(
            'Protein, carbs and fat',
            'Fehérje, szénhidrát és zsír',
            'Proteine, carbohidrați și grăsimi',
          ),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(
          t(
            'These are your macronutrients. This choice divides the same daily calorie budget between them; it does not change your weight-loss pace.',
            'Ezek a makrotápanyagok. Itt ugyanazt a napi kalóriakeretet osztod fel közöttük; ez a választás nem módosítja a fogyás ütemét.',
            'Aceștia sunt macronutrienții. Alegerea împarte același buget caloric zilnic între ei; nu schimbă ritmul de slăbire.',
          ),
          style: const TextStyle(color: NutriColors.muted),
        ),
        const SizedBox(height: 12),
        for (final option in ['protein_focus', 'balanced']) ...[
          Semantics(
            selected: value == option,
            checked: value == option,
            inMutuallyExclusiveGroup: true,
            button: true,
            child: Material(
              color: value == option
                  ? NutriColors.primary.withValues(alpha: .13)
                  : NutriColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: value == option
                      ? NutriColors.primary
                      : NutriColors.muted.withValues(alpha: .25),
                ),
              ),
              child: InkWell(
                key: ValueKey('macro-choice:$option'),
                borderRadius: BorderRadius.circular(18),
                onTap: onChanged == null ? null : () => onChanged!(option),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        value == option
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: value == option
                            ? NutriColors.primary
                            : NutriColors.muted,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              option == 'protein_focus'
                                  ? t(
                                'Protein based on your weight',
                                'Fehérje a testsúlyod alapján',
                                'Proteine după greutatea ta',
                              )
                                  : t(
                                'Fixed proportions',
                                'Rögzített arányok',
                                'Proporții fixe',
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              option == 'protein_focus'
                                  ? t(
                                'Protein: g/kg set below. Fat: 30% of calories. Carbs: the remainder. Protein stays within the app’s 35% calorie limit.',
                                'Fehérje: a lent megadott g/kg szerint. Zsír: a kalória 30%-a. Szénhidrát: a fennmaradó rész. A fehérje legfeljebb a keret 35%-a lehet.',
                                'Proteine: valoarea g/kg de mai jos. Grăsimi: 30% din calorii. Carbohidrați: restul. Proteinele sunt limitate la 35% din calorii.',
                              )
                                  : t(
                                '20% protein · 50% carbs · 30% fat. The amount of protein depends on your calorie budget.',
                                '20% fehérje · 50% szénhidrát · 30% zsír. A fehérje mennyisége a kalóriakerettől függ.',
                                '20% proteine · 50% carbohidrați · 30% grăsimi. Cantitatea de proteine depinde de bugetul caloric.',
                              ),
                              style: const TextStyle(color: NutriColors.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}
