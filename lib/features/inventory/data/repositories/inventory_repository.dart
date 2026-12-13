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

  Future<List<InventoryItem>> getInventoryItems([String? dateStr]) async {
    final targetDate = dateStr ?? DateTime.now().toIso8601String().split('T')[0];
    final db = await dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT 
        fi.id, 
        fi.product_id, 
        fi.date_str,
        fi.quantity, 
        fi.unit, 
        fi.updated_at,
        pc.canonical_name,
        pc.category
      FROM fridge_inventory fi
      JOIN product_catalog pc ON fi.product_id = pc.id
      WHERE fi.date_str = ?
      ORDER BY pc.category, pc.canonical_name
    ''', [targetDate]);

    return maps.map((map) => InventoryItem.fromMap(map)).toList();
  }

  /// Restock logic: Updates product quantity in fridge inventory for a specific date to match new scan results.
  Future<void> applyScanRestock(List<DetectedItem> confirmedItems, String targetDateStr) async {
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
          where: 'product_id = ? AND date_str = ?',
          whereArgs: [productId, targetDateStr],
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
              'date_str': targetDateStr,
              'quantity': item.quantity,
              'unit': item.unit,
              'updated_at': now,
            },
          );
        }
      }
    });
  }

  Future<void> addOrUpdateManualItem({
    required String rawName,
    required double quantity,
    required String unit,
    required String dateStr,
    String category = 'Прочее',
  }) async {
    final catalogItem = await catalogRepository.createOrGetProduct(
      rawName,
      category,
      unit,
    );

    final db = await dbHelper.database;
    final now = DateTime.now().toIso8601String();

    final existing = await db.query(
      'fridge_inventory',
      where: 'product_id = ? AND date_str = ?',
      whereArgs: [catalogItem.id, dateStr],
    );

    if (existing.isNotEmpty) {
      final existingId = existing.first['id'] as String;
      final currentQty = (existing.first['quantity'] as num).toDouble();
      await db.update(
        'fridge_inventory',
        {
          'quantity': currentQty + quantity,
          'unit': unit,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [existingId],
      );
    } else {
      final invId = 'inv_${DateTime.now().microsecondsSinceEpoch}';
      await db.insert(
        'fridge_inventory',
        {
          'id': invId,
          'product_id': catalogItem.id,
          'date_str': dateStr,
          'quantity': quantity,
          'unit': unit,
          'updated_at': now,
        },
      );
    }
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
