import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n/account_strings.dart';
import '../../data/models/food_reference.dart';

Future<void> showFoodSource(
    BuildContext context,
    String lang, {
      FoodReference? food,
    }) => showDialog<void>(
  context: context,
  builder: (context) {
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    final usda = food?.isUsda ?? true;
    final url =
        food?.sourceUrl ?? 'https://fdc.nal.usda.gov/download-datasets/';
    return AlertDialog(
      title: Text(t('Food data', 'Élelmiszeradatok', 'Date despre alimente')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              food?.sourceLabel ?? 'USDA Foundation Foods · 2026-10',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            if (food != null) ...[
              Text(food.en),
              const SizedBox(height: 8),
              Text('ID: ${food.sourceCode}'),
              if (food.published.isNotEmpty)
                Text(
                  '${t('Record published', 'Bejegyzés közzététele', 'Publicarea înregistrării')}: ${food.published}',
                ),
              const SizedBox(height: 12),
            ],
            if (usda) ...[
              Text(
                t(
                  'The database release is October 2026. Individual records and laboratory measurements may be older. The displayed short names are app translations; the original description is retained.',
                  'Az adatbázis kiadása 2026. októberi. Egyes bejegyzések és laborvizsgálatok régebbiek lehetnek. A rövid nevek appfordítások; az eredeti leírás megmarad.',
                  'Baza de date este ediția octombrie 2026. Unele înregistrări și analize pot fi mai vechi. Denumirile scurte sunt traduceri ale aplicației; descrierea originală se păstrează.',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                t(
                  'USDA carbohydrate values include dietary fibre. They can differ from EU package carbohydrate values. We retain the source values and source kcal rather than inventing missing nutrients or recalculating energy.',
                  'Az USDA szénhidrátadata a rostot is tartalmazza, ezért eltérhet az EU-s címkék szénhidrátadatától. A forrásértékeket és kalóriát tartjuk meg; a hiányzó tápanyagokat nem találjuk ki.',
                  'Glucidele USDA includ fibrele și pot diferi de valorile de pe etichetele UE. Păstrăm valorile și caloriile sursei; nu inventăm nutrienți lipsă.',
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'USDA FoodData Central · Foundation Foods\nPublic-domain / CC0 data.',
              ),
            ] else
              const Text(
                'Public Health England · CoFID 2021\nCrown copyright 2021.\nOpen Government Licence v3.0.\nThis older source is retained for previously saved entries.',
              ),
            const SizedBox(height: 12),
            SelectableText(url),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            final uri = Uri.tryParse(url);
            if (uri == null || uri.scheme != 'https') return;
            try {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            } catch (_) {}
          },
          child: Text(t('Open source', 'Forrás megnyitása', 'Deschide sursa')),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('Close', 'Bezárás', 'Închide')),
        ),
      ],
    );
  },
);
