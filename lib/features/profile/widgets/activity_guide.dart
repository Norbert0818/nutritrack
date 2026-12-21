import 'package:material_ui/material_ui.dart';
import '../../../core/l10n/account_strings.dart';
import '../../../core/ui/app_theme.dart';

Future<String?> showActivityGuide(
    BuildContext context, {
      required String lang,
      required String selected,
    }) {
  String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
  final options = [
    (
    'sedentary',
    Icons.chair_outlined,
    t('Mostly sitting', 'Többnyire ülő életmód', 'Mai mult sedentar'),
    t(
      'Mostly seated work and leisure; little purposeful movement. A short walk does not automatically make the whole day active.',
      'Többnyire ülő munka és szabadidő, kevés szándékos mozgással. Egy rövid séta önmagában nem teszi aktívvá az egész napot.',
      'Muncă și timp liber mai ales așezat, cu puțină mișcare intenționată. O plimbare scurtă nu face automat întreaga zi activă.',
    ),
    ),
    (
    'light',
    Icons.directions_walk_outlined,
    t('Light activity', 'Könnyű aktivitás', 'Activitate ușoară'),
    t(
      'Seated work with regular walking and light exercise, or some standing and light movement during work.',
      'Ülő munka rendszeres sétával és könnyű edzéssel, vagy részben álló, könnyű mozgással járó munka.',
      'Muncă sedentară cu plimbări regulate și exerciții ușoare sau muncă parțial în picioare cu mișcare ușoară.',
    ),
    ),
    (
    'moderate',
    Icons.directions_run_outlined,
    t('Moderate activity', 'Közepes aktivitás', 'Activitate moderată'),
    t(
      'Regular moderate training combined with meaningful daily movement. Consider the remaining hours of your day too.',
      'Rendszeres közepes edzés érdemi napi mozgással együtt. A nap többi óráját is vedd figyelembe.',
      'Antrenamente moderate regulate împreună cu mișcare zilnică semnificativă. Ia în calcul și restul orelor din zi.',
    ),
    ),
    (
    'active',
    Icons.fitness_center_outlined,
    t('High activity', 'Magas aktivitás', 'Activitate ridicată'),
    t(
      'A physically demanding job or substantial daily movement combined with frequent hard training.',
      'Fizikailag megterhelő munka, vagy sok mindennapos mozgás gyakori, intenzív edzéssel együtt.',
      'Muncă fizică solicitantă sau multă mișcare zilnică împreună cu antrenamente intense frecvente.',
    ),
    ),
    (
    'athlete',
    Icons.sports_outlined,
    t(
      'Very high / athlete',
      'Nagyon magas / sportoló',
      'Foarte ridicată / sportiv',
    ),
    t(
      'Sustained very demanding physical work and training, or an athlete workload. This is uncommon for an ordinary office routine.',
      'Tartósan nagyon megterhelő fizikai munka és edzés, vagy sportolói terhelés. Szokásos irodai napirendnél ez ritka.',
      'Muncă fizică și antrenamente foarte solicitante susținute sau volum de sportiv. Este rar pentru un program obișnuit de birou.',
    ),
    ),
  ];
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => FractionallySizedBox(
      heightFactor: .9,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    t(
                      'Your whole day matters',
                      'Az egész napod számít',
                      'Contează întreaga zi',
                    ),
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  key: const Key('close-activity-guide'),
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              children: [
                Text(
                  t(
                    'Work, walking, housework and training all contribute. One gym session is only part of the day. Step counts are useful context, not strict category boundaries.',
                    'A munka, séta, házimunka és edzés együtt számít. Egy konditermi edzés csak a nap egy része. A lépésszám támpont, nem merev kategóriahatár.',
                    'Munca, mersul, treburile casnice și antrenamentele contează împreună. O ședință la sală este doar o parte din zi. Pașii sunt un reper, nu o graniță fixă între categorii.',
                  ),
                ),
                const SizedBox(height: 16),
                for (final o in options)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      child: InkWell(
                        key: Key('activity-option:${o.$1}'),
                        borderRadius: BorderRadius.circular(24),
                        onTap: () => Navigator.pop(ctx, o.$1),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(o.$2, color: NutriColors.primary),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      o.$3,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (selected == o.$1)
                                    const Icon(
                                      Icons.check_circle_outline,
                                      color: NutriColors.primary,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(o.$4),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                Text(
                  t(
                    'These categories estimate energy expenditure. Check your recorded weight trend over time and adjust the estimate when needed.',
                    'Ezek a kategóriák az energiafelhasználást becsülik. Idővel ellenőrizd a rögzített testsúlytrendet, és szükség esetén módosítsd a becslést.',
                    'Categoriile estimează consumul energetic. Urmărește evoluția greutății în timp și ajustează estimarea când este necesar.',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
