import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:uuid/uuid.dart';

import '../../core/l10n/food_strings.dart';
import '../../core/ui/app_theme.dart';
import '../../core/ui/motion.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/models.dart';
import '../../data/services/barcode_service.dart';
import 'product_forms.dart';
import 'base_food_browser.dart';
import 'community_products.dart';
import '../../core/l10n/account_strings.dart';
import '../../data/local/community_product_providers.dart';

Future<CustomFoodItem?> scanProduct(BuildContext context, WidgetRef ref) async {
  final lang = ref.read(profileProvider).lang,
      scope = ref.read(hiveCacheProvider).scope;
  final service = ref.read(barcodeServiceProvider);
  String t(String key) => FoodStrings.t(lang, key);
  var scanned = false;
  final code = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheet) => SizedBox(
      height: MediaQuery.sizeOf(sheet).height * .72,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              t('scanning'),
              style: Theme.of(sheet).textTheme.titleLarge,
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: MobileScanner(
                onDetect: (capture) {
                  final value = capture.barcodes.firstOrNull?.rawValue;
                  if (!scanned &&
                      sheet.mounted &&
                      value != null &&
                      value.isNotEmpty &&
                      value.length <= 128) {
                    scanned = true;
                    Navigator.pop(sheet, value);
                  }
                },
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(sheet),
            child: Text(t('cancel')),
          ),
        ],
      ),
    ),
  );
  if (code == null ||
      !context.mounted ||
      ref.read(hiveCacheProvider).scope != scope)
    return null;
  final navigator = Navigator.of(context);
  final loader = DialogRoute<void>(
    context: context,
    builder: (_) => AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 18),
          Text(t('lookup')),
        ],
      ),
    ),
  );
  navigator.push(loader);
  BarcodeProduct? found;
  try {
    found = await service
        .lookupBarcode(code)
        .timeout(const Duration(seconds: 12));
  } catch (_) {
    /* Manual label entry stays available offline. */
  }
  final stillOpen = loader.isActive;
  if (stillOpen) navigator.removeRoute(loader);
  if (!stillOpen ||
      !context.mounted ||
      ref.read(hiveCacheProvider).scope != scope)
    return null;
  if (found == null)
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(t('scan_missing'))));
  final draft = found == null
      ? null
      : CustomFoodItem(
    id: const Uuid().v4(),
    title: found.name,
    barcode: code,
    calories: found.kcalPer100g,
    protein: found.proteinPer100g,
    carbs: found.carbsPer100g,
    fat: found.fatPer100g,
  );
  return navigator.push<CustomFoodItem>(
    AppPageRoute(
      builder: (_) => ProductForm(initial: draft, barcode: code),
    ),
  );
}

class ProductsScreen extends ConsumerStatefulWidget {
  final bool embedded;
  const ProductsScreen({super.key, this.embedded = false});
  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  String _query = '';
  String _mode = 'base';
  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang,
        foods = ref.watch(customFoodsProvider);
    String t(String key) => FoodStrings.t(lang, key);
    final filtered = foods
        .where(
          (food) =>
          '${food.title} ${food.storeHint ?? ''} ${food.barcode ?? ''}'
              .toLowerCase()
              .contains(_query),
    )
        .toList();
    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(
        title: Text(t('products')),
        actions: [
          IconButton(
            tooltip: t('scan'),
            icon: const Icon(Icons.qr_code_scanner_rounded),
            onPressed: () => scanProduct(context, ref),
          ),
        ],
      ),
      floatingActionButton: widget.embedded
          ? null
          : PressScale(
        child: FloatingActionButton.extended(
          onPressed: () => Navigator.push(
            context,
            AppPageRoute(builder: (_) => const ProductForm()),
          ),
          icon: const Icon(Icons.add_rounded),
          label: Text(t('new_product')),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in [
                  (
                  'base',
                  accountText(
                    lang,
                    'Basic foods',
                    'Alapélelmiszerek',
                    'Alimente de bază',
                  ),
                  ),
                  (
                  'community',
                  accountText(
                    lang,
                    'Community',
                    'Közös termékek',
                    'Comunitate',
                  ),
                  ),
                  (
                  'mine',
                  accountText(
                    lang,
                    'My products',
                    'Saját termékek',
                    'Produsele mele',
                  ),
                  ),
                ])
                  ChoiceChip(
                    label: Text(option.$2),
                    selected: _mode == option.$1,
                    onSelected: (_) => setState(() {
                      _mode = option.$1;
                      _query = '';
                    }),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: TextField(
              key: ValueKey('search-products-$_mode'),
              onChanged: (v) => setState(() => _query = v.toLowerCase().trim()),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: t('search_food'),
              ),
            ),
          ),
          Expanded(
            child: _mode == 'base'
                ? BaseFoodBrowser(
              query: _query,
              onSelected: (food) => showProductPortion(
                context,
                food.asProduct(lang),
                date: ref.read(selectedDateProvider),
                reference: food,
              ),
            )
                : _mode == 'community'
                ? CommunityProductsBrowser(
              query: _query,
              onSelected: (food) => showProductPortion(
                context,
                food,
                date: ref.read(selectedDateProvider),
                shared: true,
              ),
            )
                : foods.isEmpty
                ? Center(
              child: EmptyPanel(
                icon: Icons.kitchen_outlined,
                title: t('no_products'),
                message: t('no_products_note'),
                action: FilledButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    AppPageRoute(builder: (_) => const ProductForm()),
                  ),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(t('new_product')),
                ),
              ),
            )
                : filtered.isEmpty
                ? Center(child: Text(t('no_results')))
                : ListView.separated(
              key: const PageStorageKey('my-product-list'),
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemCount: filtered.length,
              itemBuilder: (_, i) {
                final food = filtered[i];
                return AppReveal(
                  key: ValueKey(food.id),
                  order: i,
                  child: ProductTile(
                    food: food,
                    lang: lang,
                    onTap: () async {
                      final saved = await showProductPortion(
                        context,
                        food,
                        date: ref.read(selectedDateProvider),
                      );
                      if (saved == true && context.mounted)
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(t('saved'))),
                        );
                    },
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) async {
                        if (action == 'edit') {
                          Navigator.push(
                            context,
                            AppPageRoute(
                              builder: (_) => ProductForm(initial: food),
                            ),
                          );
                        } else {
                          final scope = ref.read(hiveCacheProvider).scope;
                          final notifier = ref.read(
                            customFoodsProvider.notifier,
                          );
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (dialog) => AlertDialog(
                              title: Text(t('delete_title')),
                              content: Text(
                                accountText(
                                  lang,
                                  'Remove from your list. A label already shared remains available to other users.',
                                  'A saját listádból törlöd. A már megosztott címke továbbra is elérhető marad másoknak.',
                                  'Elimini produsul din lista proprie. O etichetă deja partajată rămâne disponibilă celorlalți.',
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(dialog, false),
                                  child: Text(t('cancel')),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.pop(dialog, true),
                                  child: Text(t('delete')),
                                ),
                              ],
                            ),
                          );
                          if (confirmed == true &&
                              mounted &&
                              ref.read(hiveCacheProvider).scope ==
                                  scope) {
                            try {
                              await notifier.deleteFood(food.id);
                              if (mounted &&
                                  ref.read(hiveCacheProvider).scope ==
                                      scope)
                                await ref
                                    .read(productSharingProvider.notifier)
                                    .cancel(food.id);
                            } catch (_) {
                              if (context.mounted)
                                ScaffoldMessenger.of(context)
                                    .showSnackBar(
                                  SnackBar(
                                    content: Text(t('save_failed')),
                                  ),
                                );
                            }
                          }
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'edit',
                          child: Text(t('edit')),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(t('delete')),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class ProductTile extends StatelessWidget {
  final CustomFoodItem food;
  final String lang;
  final VoidCallback onTap;
  final Widget? trailing;
  const ProductTile({
    super.key,
    required this.food,
    required this.lang,
    required this.onTap,
    this.trailing,
  });
  @override
  Widget build(BuildContext context) => PressScale(
    child: Card(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        leading: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: NutriColors.secondary.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(
            Icons.inventory_2_outlined,
            color: NutriColors.secondary,
          ),
        ),
        title: Text(
          food.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (food.storeHint?.isNotEmpty == true)
                Text(
                  food.storeHint!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: NutriColors.muted,
                    fontSize: 12,
                  ),
                ),
              Text(
                '${FoodStrings.number(food.per100.kcal)} kcal / 100 ${food.unit}',
                style: const TextStyle(color: NutriColors.muted, fontSize: 12),
              ),
              if (food.portionAmount != null)
                Text(
                  '${FoodStrings.number(food.defaultAmount)} ${food.unit} · ${FoodStrings.number(food.nutrition.kcal * food.defaultAmount / food.servingGrams)} kcal',
                  style: const TextStyle(
                    color: NutriColors.primary,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ),
        onTap: onTap,
        trailing:
        trailing ??
            const Icon(
              Icons.add_circle_outline_rounded,
              color: NutriColors.primary,
            ),
      ),
    ),
  );
}
