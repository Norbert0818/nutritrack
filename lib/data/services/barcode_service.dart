import 'dart:convert';

import 'package:http/http.dart' as http;

class BarcodeProduct {
  final String barcode;
  final String name;
  final int kcalPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;

  const BarcodeProduct({
    required this.barcode,
    required this.name,
    required this.kcalPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,
  });
}

class BarcodeService {
  Future<BarcodeProduct?> lookupBarcode(String barcode) async {
    final uri = Uri.parse(
      'https://world.openfoodfacts.org/api/v2/product/$barcode.json',
    );
    final response = await http.get(uri);

    if (response.statusCode != 200) return null;

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (data['status'] != 1 || data['product'] == null) return null;

    final product = data['product'] as Map<String, dynamic>;
    final nutriments = (product['nutriments'] as Map<String, dynamic>?) ?? {};

    final name = (product['product_name'] as String?)?.trim();
    if (name == null || name.isEmpty) return null;

    return BarcodeProduct(
      barcode: barcode,
      name: name,
      kcalPer100g: ((nutriments['energy-kcal_100g'] as num?) ?? 0).round(),
      proteinPer100g: ((nutriments['proteins_100g'] as num?) ?? 0).toDouble(),
      carbsPer100g: ((nutriments['carbohydrates_100g'] as num?) ?? 0)
          .toDouble(),
      fatPer100g: ((nutriments['fat_100g'] as num?) ?? 0).toDouble(),
    );
  }
}
