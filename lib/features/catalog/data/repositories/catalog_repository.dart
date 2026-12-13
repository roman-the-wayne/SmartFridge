import 'package:sqflite/sqflite.dart';
import '../../../../core/database/database_helper.dart';
import '../../domain/models/product_catalog_item.dart';

class CatalogRepository {
  final DatabaseHelper dbHelper;

  CatalogRepository({DatabaseHelper? dbHelper})
      : dbHelper = dbHelper ?? DatabaseHelper.instance;

  Future<List<ProductCatalogItem>> getAllCatalogProducts() async {
    final db = await dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query('product_catalog');
    return maps.map((map) => ProductCatalogItem.fromMap(map)).toList();
  }

  Future<ProductCatalogItem?> matchProductByRawName(String rawName) async {
    final catalog = await getAllCatalogProducts();
    final normalizedRaw = rawName.trim().toLowerCase();

    // 1. Exact match
    for (final item in catalog) {
      if (item.canonicalName.toLowerCase() == normalizedRaw) {
        return item;
      }
    }

    // 2. Partial / Substring match
    for (final item in catalog) {
      final canonical = item.canonicalName.toLowerCase();
      if (normalizedRaw.contains(canonical) || canonical.contains(normalizedRaw)) {
        return item;
      }
    }

    return null;
  }

  Future<ProductCatalogItem> createOrGetProduct(
    String rawName,
    String category,
    String defaultUnit, {
    int? defaultShelfLifeDays,
  }) async {
    final matched = await matchProductByRawName(rawName);
    if (matched != null) return matched;

    final db = await dbHelper.database;
    final id = 'prod_${DateTime.now().millisecondsSinceEpoch}';

    int shelfLife = defaultShelfLifeDays ?? 7;
    if (defaultShelfLifeDays == null) {
      final catLower = category.toLowerCase();
      if (catLower.contains('молоч')) {
        shelfLife = 7;
      } else if (catLower.contains('мясо') || catLower.contains('колбас')) {
        shelfLife = 5;
      } else if (catLower.contains('фрукт')) {
        shelfLife = 14;
      } else if (catLower.contains('овощ')) {
        shelfLife = 7;
      } else if (catLower.contains('напит')) {
        shelfLife = 30;
      }
    }

    final newItem = ProductCatalogItem(
      id: id,
      canonicalName: rawName.trim(),
      category: category,
      defaultUnit: defaultUnit,
      defaultShelfLifeDays: shelfLife,
      createdAt: DateTime.now(),
    );

    await db.insert(
      'product_catalog',
      newItem.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    return newItem;
  }
}
