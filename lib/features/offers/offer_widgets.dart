import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/offer_pricing.dart';
import '../../data/local/offer_providers.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/catalogue_offer.dart';
import 'offers_screen.dart';

String offerText(String lang, String en, String hu, String ro) => lang == 'hu'
    ? hu
    : lang == 'ro'
    ? ro
    : en;

class OffersShortcut extends ConsumerStatefulWidget {
  final String lang;
  const OffersShortcut({super.key, required this.lang});
  @override
  ConsumerState<OffersShortcut> createState() => _OffersShortcutState();
}

class _OffersShortcutState extends ConsumerState<OffersShortcut>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(offersProvider.notifier).refresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed)
      ref.read(offersProvider.notifier).refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(offersProvider), lang = widget.lang;
    final day = state.preferences.purchaseDay(ref.watch(selectedDateProvider));
    final count = state.newFavoriteOffers(day).length;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.local_offer_outlined),
        title: Text(
          offerText(
            lang,
            'Shop offers & product favorites',
            'Bolti akciók és termékkedvencek',
            'Oferte și produse favorite',
          ),
        ),
        subtitle: Text(
          count > 0
              ? offerText(
            lang,
            '$count new favorite offers',
            '$count új ajánlat a kedvenceidhez',
            '$count oferte noi la favorite',
          )
              : offerText(
            lang,
            state.preferences.enabled
                ? 'Offer-aware planning is on'
                : 'Set up offer-aware planning',
            state.preferences.enabled
                ? 'Akciókat figyelembe vevő tervezés bekapcsolva'
                : 'Akciós menütervezés beállítása',
            state.preferences.enabled
                ? 'Planificarea cu oferte este activă'
                : 'Configurează meniul cu oferte',
          ),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const OffersScreen())),
      ),
    );
  }
}

class OfferBasketSummary extends StatelessWidget {
  final BasketQuote quote;
  final OfferPreferences preferences;
  final String purchaseDate, lang;
  final bool fullWeek;
  const OfferBasketSummary({
    super.key,
    required this.quote,
    required this.preferences,
    required this.purchaseDate,
    required this.lang,
    this.fullWeek = true,
  });
  @override
  Widget build(BuildContext context) {
    final budget = preferences.weeklyBudget;
    final total = quote.knownTotal.toStringAsFixed(2);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              offerText(
                lang,
                quote.complete
                    ? 'Estimated basket: $total lei'
                    : 'Priced items: $total lei',
                quote.complete
                    ? 'Becsült kosár: $total lej'
                    : 'Ismert árú tételek: $total lej',
                quote.complete
                    ? 'Coș estimat: $total lei'
                    : 'Produse cu preț: $total lei',
              ),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
            ),
            const SizedBox(height: 4),
            Text(
              offerText(
                lang,
                'Purchase date: $purchaseDate',
                'Bevásárlás napja: $purchaseDate',
                'Data cumpărăturilor: $purchaseDate',
              ),
            ),
            if (!quote.complete)
              Text(
                offerText(
                  lang,
                  '${quote.unknown.length} ingredients have no confirmed price; total and budget cannot be verified.',
                  '${quote.unknown.length} alapanyaghoz nincs megerősített ár; a végösszeg és a keret betartása még nem ellenőrizhető.',
                  '${quote.unknown.length} ingrediente fără preț confirmat; totalul și bugetul nu pot fi verificate.',
                ),
                style: TextStyle(color: Colors.amber.shade700),
              ),
            if (budget != null && fullWeek)
              Text(
                offerText(
                  lang,
                  'Weekly budget: ${budget.toStringAsFixed(2)} lei${quote.knownTotal > budget
                      ? ' • already exceeded'
                      : quote.complete
                      ? ' • within the estimate'
                      : ''}',
                  'Heti keret: ${budget.toStringAsFixed(2)} lej${quote.knownTotal > budget
                      ? ' • már az ismert összeg is több'
                      : quote.complete
                      ? ' • a becslés belefér'
                      : ''}',
                  'Buget săptămânal: ${budget.toStringAsFixed(2)} lei${quote.knownTotal > budget
                      ? ' • depășit deja'
                      : quote.complete
                      ? ' • estimarea se încadrează'
                      : ''}',
                ),
              ),
            for (final item in quote.byStore.entries)
              Text(
                '${item.key.toUpperCase()}: ${item.value.toStringAsFixed(2)} lei',
              ),
            const SizedBox(height: 4),
            Text(
              offerText(
                lang,
                'Whole packages are included. Prices and stock can vary; transport is excluded.',
                'Teljes csomagokkal számolunk. Az ár és a készlet változhat; az utazás nincs az összegben.',
                'Sunt incluse ambalajele întregi. Prețurile și stocul pot varia; transportul nu este inclus.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
