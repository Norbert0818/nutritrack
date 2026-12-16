import 'package:material_ui/material_ui.dart';
import '../../../core/l10n/account_strings.dart';

class WeeklyPaceControl extends StatelessWidget {
  final String lang;
  final double value;
  final ValueChanged<double>? onChanged;
  const WeeklyPaceControl({
    super.key,
    required this.lang,
    required this.value,
    this.onChanged,
  });
  String _amount(double number) =>
      number.abs().toStringAsFixed(2).replaceAll('.', lang == 'en' ? '.' : ',');
  @override
  Widget build(BuildContext context) {
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    final paces = <double>{
      if (value < 0) ...[-1.0, -.75, -.5, -.25] else ...[.25, .5],
      if (value.isFinite && value != 0) value,
    }.toList()..sort();
    String label(double pace) => pace == 0
        ? t('Maintain my weight', 'Testsúly megtartása', 'Menținerea greutății')
        : pace < 0
        ? t(
      'Lose ${_amount(pace)} kg per week',
      'Heti ${_amount(pace)} kg fogyás',
      'Slăbire cu ${_amount(pace)} kg/săptămână',
    )
        : t(
      'Gain ${_amount(pace)} kg per week',
      'Heti ${_amount(pace)} kg gyarapodás',
      'Creștere cu ${_amount(pace)} kg/săptămână',
    );
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t(
                'How fast would you like your weight to change?',
                'Milyen gyors testsúlyváltozást szeretnél?',
                'Cât de repede dorești să se schimbe greutatea?',
              ),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              key: const Key('choose-goal'),
              icon: Icon(
                value < 0
                    ? Icons.trending_down
                    : value > 0
                    ? Icons.trending_up
                    : Icons.balance,
              ),
              label: Text(
                value < 0
                    ? t('Weight loss', 'Fogyás', 'Slăbire')
                    : value > 0
                    ? t('Weight gain', 'Gyarapodás', 'Creștere în greutate')
                    : t(
                  'Maintain my weight',
                  'Testsúly megtartása',
                  'Menținerea greutății',
                ),
              ),
              onPressed: onChanged == null
                  ? null
                  : () => showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                isScrollControlled: true,
                builder: (sheetContext) => SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          t(
                            'For the next period I would like to…',
                            'A következő időszakban ezt szeretném…',
                            'În perioada următoare doresc să…',
                          ),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 20),
                        for (final mode in [-1, 0, 1])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 18,
                                ),
                              ),
                              icon: Icon(
                                mode < 0
                                    ? Icons.trending_down
                                    : mode > 0
                                    ? Icons.trending_up
                                    : Icons.balance,
                              ),
                              label: Text(
                                mode < 0
                                    ? t(
                                  'Lose weight',
                                  'Fogyni',
                                  'Slăbesc',
                                )
                                    : mode > 0
                                    ? t(
                                  'Gain weight',
                                  'Gyarapodni',
                                  'Cresc în greutate',
                                )
                                    : t(
                                  'Maintain my weight',
                                  'Megtartani a testsúlyomat',
                                  'Îmi mențin greutatea',
                                ),
                              ),
                              onPressed: () {
                                Navigator.pop(sheetContext);
                                onChanged!(
                                  mode < 0
                                      ? (value < 0 ? value : -.5)
                                      : mode > 0
                                      ? (value > 0 ? value : .25)
                                      : 0,
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (value != 0) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<double>(
                key: ValueKey('weekly-pace:${value < 0 ? 'loss' : 'gain'}'),
                initialValue: value,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: t(
                    'Desired weekly pace',
                    'Kívánt heti ütem',
                    'Ritmul săptămânal dorit',
                  ),
                ),
                items: [
                  for (final pace in paces)
                    DropdownMenuItem(
                      value: pace,
                      child: Text(
                        label(pace),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: onChanged == null
                    ? null
                    : (pace) => onChanged!(pace!),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              value == 0
                  ? t(
                'The app aims to keep your current weight stable.',
                'Az app a jelenlegi testsúlyod megtartásához számol napi keretet.',
                'Aplicația calculează o țintă zilnică pentru menținerea greutății actuale.',
              )
                  : t(
                'This means about ${_amount(value)} kg ${value < 0 ? 'less' : 'more'} over 7 days, or ${_amount(value * 4)} kg over 4 weeks. It is not your total weight goal.',
                'Ez 7 nap alatt körülbelül ${_amount(value)} kg ${value < 0 ? 'mínuszt' : 'pluszt'} jelent, 4 hét alatt ${_amount(value * 4)} kg-ot. Ez a heti változás, nem a teljes célsúly.',
                'Înseamnă aproximativ ${_amount(value)} kg ${value < 0 ? 'în minus' : 'în plus'} în 7 zile, adică ${_amount(value * 4)} kg în 4 săptămâni. Este ritmul săptămânal, nu greutatea țintă totală.',
              ),
            ),
            const SizedBox(height: 6),
            Text(
              t(
                'This is a requested pace, not a promise. Calorie limits can produce a slower estimate; the preview shows the applied pace.',
                'Ez kívánt ütem, nem garantált eredmény. A kalóriakorlátok miatt az alkalmazott becslés lassabb lehet; ezt a célok előnézete mutatja.',
                'Este ritmul dorit, nu o garanție. Limitele calorice pot duce la o estimare mai lentă; previzualizarea arată ritmul aplicat.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
