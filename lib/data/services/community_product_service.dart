import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

class ProductPublication {
  final String status;
  final CustomFoodItem? product;
  const ProductPublication(this.status, this.product);
}

class CommunityProductService {
  final SupabaseClient client;
  final String? ownerId;
  CommunityProductService(this.client, {this.ownerId});
  static const columns =
      'id,title,store_hint,barcode,unit,serving_grams,calories,protein,carbs,fat,fiber,saturated_fat,sugar,salt,portion_amount,revision,updated_at';
  void _requireOwner() {
    final s = client.auth.currentSession;
    if (ownerId == null ||
        s == null ||
        s.isExpired ||
        s.user.isAnonymous ||
        s.user.id != ownerId) {
      throw StateError('account_required');
    }
  }

  /// Never transmit a private note, profile or owner identifier.
  static Map<String, dynamic> publicLabel(CustomFoodItem food) {
    food.validate();
    final n = food.per100;
    return {
      'id': food.id,
      'title': food.title.trim(),
      'store_hint': food.storeHint,
      'barcode': food.barcode,
      'unit': food.unit,
      'serving_grams': 100,
      'calories': n.kcal,
      'protein': n.protein,
      'carbs': n.carbs,
      'fat': n.fat,
      'fiber': food.scaledLabel(food.fiber, 100),
      'saturated_fat': food.scaledLabel(food.saturatedFat, 100),
      'sugar': food.scaledLabel(food.sugar, 100),
      'salt': food.scaledLabel(food.salt, 100),
      'portion_amount': food.portionAmount,
    };
  }

  Future<ProductPublication> publish(CustomFoodItem food) async {
    _requireOwner();
    final result = Map<String, dynamic>.from(
      await client.rpc(
        'publish_community_product',
        params: {'p_food': publicLabel(food)},
      ) as Map,
    );
    _requireOwner();
    final status = result['status'] as String;
    if (![
      'published',
      'updated',
      'reused',
      'conflict',
      'blocked',
    ].contains(status))
      throw const FormatException('Invalid publication response');
    final product = result['product'] is Map
        ? CustomFoodItem.fromJson(
      Map<String, dynamic>.from(result['product'] as Map),
    )
        : null;
    product?.validate();
    return ProductPublication(status, product);
  }

  Future<List<CustomFoodItem>> search(String query, int page) async {
    final words = query
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s._-]', unicode: true), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(6);
    var request = client.from('community_products').select(columns);
    for (final word in words) {
      request = request.or(
        'title.ilike.%$word%,store_hint.ilike.%$word%,barcode.ilike.%$word%',
      );
    }
    final rows = await request
        .order('title')
        .order('id')
        .range(page * 40, page * 40 + 39);
    return rows.map((row) {
      final p = CustomFoodItem.fromJson(row);
      p.validate();
      return p;
    }).toList();
  }

  Future<void> report(String id, String reason) async {
    _requireOwner();
    await client.rpc(
      'report_community_product',
      params: {'p_product': id, 'p_reason': reason},
    );
    _requireOwner();
  }
}
