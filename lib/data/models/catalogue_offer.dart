import 'models.dart';

const offerStores = ['lidl', 'kaufland', 'penny', 'carrefour'];

String normalizedFoodName(String value) {
  const accents = {
    'á': 'a',
    'ă': 'a',
    'â': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ö': 'o',
    'ő': 'o',
    'ú': 'u',
    'ü': 'u',
    'ű': 'u',
    'ș': 's',
    'ş': 's',
    'ț': 't',
    'ţ': 't',
  };
  var result = value.toLowerCase().trim();
  accents.forEach((from, to) => result = result.replaceAll(from, to));
  return result.replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

// Language changes must not break saved ingredient/product assignments.
String ingredientKey(RecipeIngredient ingredient) {
  final name = [
    ingredient.name.en,
    ingredient.name.ro,
    ingredient.name.hu,
  ].firstWhere((value) => value.trim().isNotEmpty, orElse: () => '');
  return '${normalizedFoodName(name)}|${ingredient.weightState}';
}

String calendarDay(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

bool isCalendarDay(String value) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
  final parsed = DateTime.tryParse(value);
  return parsed != null && calendarDay(parsed) == value;
}

class CatalogueOffer {
  final String id, sourceId, productKey, store, title, sourceUrl;
  final String validFrom, validTo, scope, city, branch, packUnit, packageText;
  final double price, packQuantity;
  final double? regularPrice;
  final bool soldByWeight, requiresCard, requiresCoupon;
  final String conditions, checkedAt;
  final double deposit;

  const CatalogueOffer({
    required this.id,
    required this.productKey,
    required this.store,
    required this.title,
    required this.price,
    required this.packQuantity,
    required this.packUnit,
    required this.validFrom,
    required this.validTo,
    required this.sourceUrl,
    this.sourceId = 'manual',
    this.regularPrice,
    this.scope = 'national',
    this.city = '',
    this.branch = '',
    this.soldByWeight = false,
    this.requiresCard = false,
    this.requiresCoupon = false,
    this.conditions = '',
    this.checkedAt = '',
    this.packageText = '',
    this.deposit = 0,
  });

  factory CatalogueOffer.fromJson(Map<String, dynamic> json) {
    final result = CatalogueOffer(
      id: json['id'] as String,
      sourceId: json['source_id'] as String? ?? 'manual',
      productKey: json['product_key'] as String,
      store: json['store'] as String,
      title: json['title'] as String,
      price: (json['price'] as num).toDouble(),
      regularPrice: (json['regular_price'] as num?)?.toDouble(),
      packQuantity: (json['pack_quantity'] as num).toDouble(),
      packUnit: json['pack_unit'] as String,
      validFrom: json['valid_from'] as String,
      validTo: json['valid_to'] as String,
      sourceUrl: json['source_url'] as String,
      scope: json['scope'] as String? ?? 'unknown',
      city: json['city'] as String? ?? '',
      branch: json['branch'] as String? ?? '',
      soldByWeight: json['sold_by_weight'] == true,
      requiresCard: json['requires_card'] == true,
      requiresCoupon: json['requires_coupon'] == true,
      conditions: json['conditions'] as String? ?? '',
      checkedAt: json['checked_at'] as String? ?? '',
      packageText: json['package_text'] as String? ?? '',
      deposit: (json['deposit'] as num?)?.toDouble() ?? 0,
    );
    result.validate();
    return result;
  }

  void validate() {
    final url = Uri.tryParse(sourceUrl);
    if (id.isEmpty ||
        productKey.isEmpty ||
        title.trim().isEmpty ||
        !offerStores.contains(store) ||
        !price.isFinite ||
        price <= 0 ||
        !packQuantity.isFinite ||
        packQuantity <= 0 ||
        !['g', 'ml', 'each'].contains(packUnit) ||
        !isCalendarDay(validFrom) ||
        !isCalendarDay(validTo) ||
        validFrom.compareTo(validTo) > 0 ||
        !['national', 'city', 'unknown'].contains(scope) ||
        (scope == 'city' && city.trim().isEmpty) ||
        !deposit.isFinite ||
        deposit < 0 ||
        (soldByWeight && packUnit != 'g') ||
        (regularPrice != null &&
            (!regularPrice!.isFinite || regularPrice! <= 0)) ||
        url == null ||
        url.scheme != 'https' ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty) {
      throw const FormatException('Invalid catalogue offer');
    }
  }

  String get packSignature => '$packQuantity:$packUnit:$soldByWeight';
  bool validOn(String day) =>
      isCalendarDay(day) &&
          day.compareTo(validFrom) >= 0 &&
          day.compareTo(validTo) <= 0;
  bool availableFor(OfferPreferences prefs, String day) =>
      validOn(day) &&
          prefs.stores.contains(store) &&
          !requiresCoupon &&
          (!requiresCard || prefs.cards.contains(store)) &&
          (scope == 'national' ||
              (scope == 'city' &&
                  prefs.city.isNotEmpty &&
                  normalizedFoodName(city) == normalizedFoodName(prefs.city)));

  Map<String, dynamic> toJson() => {
    'id': id,
    'source_id': sourceId,
    'product_key': productKey,
    'store': store,
    'title': title,
    'price': price,
    'regular_price': regularPrice,
    'pack_quantity': packQuantity,
    'pack_unit': packUnit,
    'sold_by_weight': soldByWeight,
    'valid_from': validFrom,
    'valid_to': validTo,
    'scope': scope,
    'city': city,
    'branch': branch,
    'requires_card': requiresCard,
    'requires_coupon': requiresCoupon,
    'conditions': conditions,
    'source_url': sourceUrl,
    'checked_at': checkedAt,
    'package_text': packageText,
    'deposit': deposit,
  };
}

class ProductIngredientLink {
  final String productKey, ingredient, packSignature;
  // User-confirmed recipe grams per priced package (or weighted price unit).
  // No implicit ml->g, piece->g, raw->cooked or edible-yield conversions.
  final double recipeGramsPerPack;
  const ProductIngredientLink({
    required this.productKey,
    required this.ingredient,
    required this.packSignature,
    required this.recipeGramsPerPack,
  });
  factory ProductIngredientLink.fromJson(Map<String, dynamic> json) =>
      ProductIngredientLink(
        productKey: json['product_key'] as String,
        ingredient: json['ingredient'] as String,
        packSignature: json['pack_signature'] as String,
        recipeGramsPerPack: (json['recipe_grams_per_pack'] as num).toDouble(),
      );
  bool matches(CatalogueOffer offer) =>
      productKey == offer.productKey &&
          packSignature == offer.packSignature &&
          recipeGramsPerPack.isFinite &&
          recipeGramsPerPack > 0;
  Map<String, dynamic> toJson() => {
    'product_key': productKey,
    'ingredient': ingredient,
    'pack_signature': packSignature,
    'recipe_grams_per_pack': recipeGramsPerPack,
  };
}

class FavoriteProduct {
  final String key, title, store;
  const FavoriteProduct(this.key, this.title, this.store);
  Map<String, dynamic> toJson() => {'key': key, 'title': title, 'store': store};
  factory FavoriteProduct.fromJson(Map<String, dynamic> json) =>
      FavoriteProduct(
        json['key'] as String,
        json['title'] as String,
        json['store'] as String,
      );
}

class OfferPreferences {
  final bool enabled;
  // Empty city means genuinely national offers only; never an inferred city.
  final String city;
  final String? purchaseDate;
  final double? weeklyBudget;
  final Set<String> stores, cards, seenOfferIds;
  final Map<String, FavoriteProduct> favorites;
  final List<ProductIngredientLink> links;
  const OfferPreferences({
    this.enabled = false,
    this.city = 'Zalău',
    this.purchaseDate,
    this.weeklyBudget,
    this.stores = const {'lidl', 'kaufland', 'penny', 'carrefour'},
    this.cards = const {},
    this.favorites = const {},
    this.links = const [],
    this.seenOfferIds = const {},
  });
  String purchaseDay(String fallback, {DateTime? now}) {
    final today = calendarDay(now ?? DateTime.now());
    final chosen = purchaseDate;
    if (chosen != null && isCalendarDay(chosen) && chosen.compareTo(today) >= 0)
      return chosen;
    return isCalendarDay(fallback) && fallback.compareTo(today) >= 0
        ? fallback
        : today;
  }

  OfferPreferences copyWith({
    bool? enabled,
    String? city,
    String? purchaseDate,
    double? weeklyBudget,
    bool clearBudget = false,
    Set<String>? stores,
    Set<String>? cards,
    Map<String, FavoriteProduct>? favorites,
    List<ProductIngredientLink>? links,
    Set<String>? seenOfferIds,
  }) => OfferPreferences(
    enabled: enabled ?? this.enabled,
    city: city ?? this.city,
    purchaseDate: purchaseDate ?? this.purchaseDate,
    weeklyBudget: clearBudget ? null : weeklyBudget ?? this.weeklyBudget,
    stores: stores ?? this.stores,
    cards: cards ?? this.cards,
    favorites: favorites ?? this.favorites,
    links: links ?? this.links,
    seenOfferIds: seenOfferIds ?? this.seenOfferIds,
  );
  factory OfferPreferences.fromJson(Map<String, dynamic> json) =>
      OfferPreferences(
        enabled: json['enabled'] == true,
        city: json['city'] as String? ?? 'Zalău',
        purchaseDate: isCalendarDay(json['purchase_date'] as String? ?? '')
            ? json['purchase_date'] as String
            : null,
        weeklyBudget: (json['weekly_budget'] as num?)?.toDouble(),
        stores:
        (json['stores'] as List?)
            ?.cast<String>()
            .where(offerStores.contains)
            .toSet() ??
            offerStores.toSet(),
        cards:
        (json['cards'] as List?)
            ?.cast<String>()
            .where(offerStores.contains)
            .toSet() ??
            {},
        favorites: {
          for (final item in json['favorites'] as List? ?? [])
            (item['key'] as String): FavoriteProduct.fromJson(
              Map<String, dynamic>.from(item),
            ),
        },
        links: [
          for (final item in json['links'] as List? ?? [])
            ProductIngredientLink.fromJson(Map<String, dynamic>.from(item)),
        ],
        seenOfferIds:
        (json['seen_offer_ids'] as List?)?.cast<String>().toSet() ?? {},
      );
  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'city': city,
    'purchase_date': purchaseDate,
    'weekly_budget': weeklyBudget,
    'stores': stores.toList(),
    'cards': cards.toList(),
    'favorites': favorites.values.map((item) => item.toJson()).toList(),
    'links': links.map((item) => item.toJson()).toList(),
    'seen_offer_ids': seenOfferIds.toList(),
  };
}

class CatalogueStatus {
  final String id, store, status, checkedAt, changedAt, sourceUrl, message;
  const CatalogueStatus({
    required this.id,
    required this.store,
    required this.status,
    this.checkedAt = '',
    this.changedAt = '',
    this.sourceUrl = '',
    this.message = '',
  });
  factory CatalogueStatus.fromJson(Map<String, dynamic> json) =>
      CatalogueStatus(
        id: json['id'] as String,
        store: json['store'] as String,
        status: json['status'] as String? ?? 'pending',
        checkedAt: json['checked_at'] as String? ?? '',
        changedAt: json['changed_at'] as String? ?? '',
        sourceUrl: json['source_url'] as String? ?? '',
        message: json['message'] as String? ?? '',
      );
  Map<String, dynamic> toJson() => {
    'id': id,
    'store': store,
    'status': status,
    'checked_at': checkedAt,
    'changed_at': changedAt,
    'source_url': sourceUrl,
    'message': message,
  };
}
