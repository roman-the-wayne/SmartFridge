import '../../../../core/database/database_helper.dart';
import '../../../catalog/data/repositories/catalog_repository.dart';
import '../../../scan/domain/models/detected_item.dart';
import '../../domain/models/inventory_item.dart';

class InventoryRepository {
  final DatabaseHelper dbHelper;
  final CatalogRepository catalogRepository;

  InventoryRepository({DatabaseHelper? dbHelper, CatalogRepository? catalogRepository})
      : dbHelper = dbHelper ?? DatabaseHelper.instance,
        catalogRepository = catalogRepository ?? CatalogRepository();

  Future<List<InventoryItem>> getInventoryItems() async {
    final db = await dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT 
        fi.id, 
        fi.product_id, 
        fi.quantity, 
        fi.unit, 
        fi.updated_at,
        pc.canonical_name,
        pc.category
      FROM fridge_inventory fi
      JOIN product_catalog pc ON fi.product_id = pc.id
      ORDER BY pc.category, pc.canonical_name
    ''');

    return maps.map((map) => InventoryItem.fromMap(map)).toList();
  }

  /// Restock logic: Updates product quantity in fridge inventory to match new scan results.
  /// Example: If eggs were 5 before, and scan has 3, quantity becomes 3.
  Future<void> applyScanRestock(List<DetectedItem> confirmedItems) async {
    final db = await dbHelper.database;
    final now = DateTime.now().toIso8601String();

    final resolvedProductIds = <String>[];
    for (final item in confirmedItems) {
      var productId = item.matchedProductId ?? '';
      if (productId.isEmpty) {
        final catalogItem = await catalogRepository.createOrGetProduct(
          item.rawName,
          'Прочее',
          item.unit,
        );
        productId = catalogItem.id;
      }
      resolvedProductIds.add(productId);
    }

    await db.transaction((txn) async {
      for (var i = 0; i < confirmedItems.length; i++) {
        final item = confirmedItems[i];
        final productId = resolvedProductIds[i];

        final List<Map<String, dynamic>> existing = await txn.query(
          'fridge_inventory',
          where: 'product_id = ?',
          whereArgs: [productId],
        );

        if (existing.isNotEmpty) {
          final existingId = existing.first['id'] as String;
          await txn.update(
            'fridge_inventory',
            {
              'quantity': item.quantity,
              'unit': item.unit,
              'updated_at': now,
            },
            where: 'id = ?',
            whereArgs: [existingId],
          );
        } else {
          final invId = 'inv_${DateTime.now().microsecondsSinceEpoch}_$i';
          await txn.insert(
            'fridge_inventory',
            {
              'id': invId,
              'product_id': productId,
              'quantity': item.quantity,
              'unit': item.unit,
              'updated_at': now,
            },
          );
        }
      }
    });
  }

  Future<void> updateItemQuantity(String inventoryId, double newQuantity) async {
    final db = await dbHelper.database;
    await db.update(
      'fridge_inventory',
      {
        'quantity': newQuantity,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [inventoryId],
    );
  }

  Future<void> deleteItem(String inventoryId) async {
    final db = await dbHelper.database;
    await db.delete(
      'fridge_inventory',
      where: 'id = ?',
      whereArgs: [inventoryId],
    );
  }

  Future<void> clearInventory() async {
    final db = await dbHelper.database;
    await db.delete('fridge_inventory');
  }
}
