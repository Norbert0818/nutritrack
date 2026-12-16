import 'dart:math' as math;

import '../../data/models/catalogue_offer.dart';
import '../../data/models/models.dart';
import 'portion_planner.dart';

class IngredientNeed {
  final RecipeIngredient ingredient;
  final double grams;
  final bool quantityKnown;
  const IngredientNeed(
      this.ingredient,
      this.grams, {
        this.quantityKnown = true,
      });
  String get key => ingredientKey(ingredient);
}

class PurchaseLine {
  final CatalogueOffer offer;
  final double pricedUnits;
  final double coveredRecipeGrams;
  final List<String> ingredientKeys;
  const PurchaseLine(
      this.offer,
      this.pricedUnits,
      this.coveredRecipeGrams,
      this.ingredientKeys,
      );
  double get cost =>
      ((offer.price + offer.deposit) * pricedUnits * 100).round() / 100;
}

class BasketQuote {
  final List<PurchaseLine> purchases;
  final List<IngredientNeed> unknown;
  final int ingredientCount;
  const BasketQuote(this.purchases, this.unknown, this.ingredientCount);
  bool get complete => ingredientCount > 0 && unknown.isEmpty;
  double get knownTotal =>
      (purchases.fold<double>(0, (v, p) => v + p.cost) * 100).round() / 100;
  double get coverage => ingredientCount == 0
      ? 0
      : (ingredientCount - unknown.length) / ingredientCount;
  Map<String, double> get byStore {
    final totals = <String, double>{};
    for (final line in purchases) {
      totals.update(
        line.offer.store,
            (v) => v + line.cost,
        ifAbsent: () => line.cost,
      );
    }
    return totals;
  }
}

class OfferPricing {
  final List<CatalogueOffer> offers;
  final OfferPreferences preferences;
  final String purchaseDate;
  OfferPricing(this.offers, this.preferences, this.purchaseDate);

  late final Map<String, List<(CatalogueOffer, ProductIngredientLink)>>
  _matches = _index();
  Map<String, List<(CatalogueOffer, ProductIngredientLink)>> _index() {
    final products = <String, List<CatalogueOffer>>{};
    for (final offer in offers.where(
          (o) => o.availableFor(preferences, purchaseDate),
    )) {
      (products[offer.productKey] ??= []).add(offer);
    }
    final result = <String, List<(CatalogueOffer, ProductIngredientLink)>>{};
    for (final link in preferences.links) {
      for (final offer in products[link.productKey] ?? <CatalogueOffer>[]) {
        if (link.matches(offer))
          (result[link.ingredient] ??= []).add((offer, link));
      }
    }
    return result;
  }

  bool hasOfferForRecipe(Recipe recipe) => recipe.ingredients.any(
        (i) => _matches[ingredientKey(i)]?.isNotEmpty ?? false,
  );

  static List<IngredientNeed> aggregate(Iterable<IngredientNeed> needs) {
    final totals = <String, IngredientNeed>{};
    for (final need in needs) {
      if (!need.grams.isFinite || need.grams <= 0) continue;
      final old = totals[need.key];
      totals[need.key] = IngredientNeed(
        need.ingredient,
        (old?.grams ?? 0) + need.grams,
        quantityKnown: need.quantityKnown && (old?.quantityKnown ?? true),
      );
    }
    return totals.values.toList();
  }

  static List<IngredientNeed> forPortion(RecipePortion portion) => [
    if (portion.recipe.ingredients.isEmpty) _missingIngredients(portion.recipe),
    for (var i = 0; i < portion.recipe.ingredients.length; i++)
      IngredientNeed(
        portion.recipe.ingredients[i],
        portion.gramsForIngredient(i),
      ),
  ];
  static IngredientNeed _missingIngredients(Recipe recipe) => IngredientNeed(
    RecipeIngredient(
      name: LocalizedText(
        en: '${recipe.title.en} • ingredients not entered',
        hu: '${recipe.title.hu} • hozzávalók nincsenek megadva',
        ro: '${recipe.title.ro} • ingrediente neintroduse',
      ),
      grams: 0,
      weightState: 'missing_recipe_ingredients:${recipe.id}',
    ),
    1,
    quantityKnown: false,
  );

  static List<IngredientNeed> forLogs(
      Iterable<DailyLogEntry> logs,
      List<Recipe> recipes,
      ) {
    final index = {for (final recipe in recipes) recipe.id: recipe};
    return aggregate([
      for (final log in logs)
        if (log.source == 'plan' && index.containsKey(log.recipeId)) ...[
          if (index[log.recipeId]!.ingredients.isEmpty)
            _missingIngredients(index[log.recipeId]!),
          for (var i = 0; i < index[log.recipeId]!.ingredients.length; i++)
            IngredientNeed(
              index[log.recipeId]!.ingredients[i],
              log.gramsForIngredient(
                i,
                index[log.recipeId]!.ingredients[i].grams,
              ),
            ),
        ],
    ]);
  }

  BasketQuote quote(Iterable<IngredientNeed> requirements) {
    final needs = aggregate(requirements);
    final unknown = <IngredientNeed>[];
    final groups = <String, (CatalogueOffer, double, double, Set<String>)>{};
    for (final need in needs) {
      if (!need.quantityKnown) {
        unknown.add(need);
        continue;
      }
      CatalogueOffer? selected;
      ProductIngredientLink? selectedLink;
      var bestCost = double.infinity;
      for (final (offer, link)
      in _matches[need.key] ??
          <(CatalogueOffer, ProductIngredientLink)>[]) {
        final units = need.grams / link.recipeGramsPerPack;
        if (!units.isFinite || units > 1000000) continue;
        final cost =
            (offer.price + offer.deposit) *
                (offer.soldByWeight ? units : (units - 1e-9).ceil());
        if (!cost.isFinite || cost > 1000000000000) continue;
        if (cost < bestCost - .001 ||
            (cost == bestCost &&
                preferences.favorites.containsKey(offer.productKey))) {
          bestCost = cost;
          selected = offer;
          selectedLink = link;
        }
      }
      if (selected == null) {
        unknown.add(need);
      } else {
        final old = groups[selected.id];
        groups[selected.id] = (
        selected,
        (old?.$2 ?? 0) + need.grams / selectedLink!.recipeGramsPerPack,
        (old?.$3 ?? 0) + need.grams,
        {...?old?.$4, need.key},
        );
      }
    }
    return BasketQuote(
      [
        for (final group in groups.values)
          PurchaseLine(
            group.$1,
            group.$1.soldByWeight
                ? group.$2
                : math.max(1, (group.$2 - 1e-9).ceil()).toDouble(),
            group.$3,
            group.$4.toList(),
          ),
      ],
      unknown,
      needs.length,
    );
  }

  // Only used among recipes already close to the best nutrition fit.
  // Coverage comes first: an unknown price is never treated as a free meal.
  double preference(Iterable<IngredientNeed> needs) {
    final basket = quote(needs);
    final favoriteCount = basket.purchases
        .where((p) => preferences.favorites.containsKey(p.offer.productKey))
        .length;
    return (1 - basket.coverage) * 10000 +
        basket.knownTotal / (basket.knownTotal + 50) -
        math.min(.05, favoriteCount * .005);
  }
}
