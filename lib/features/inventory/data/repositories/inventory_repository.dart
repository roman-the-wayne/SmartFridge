import '../../../../core/database/database_helper.dart';
import '../../../catalog/data/repositories/catalog_repository.dart';
import '../../../catalog/domain/models/product_catalog_item.dart';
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
        fi.expiry_date,
        fi.added_date,
        fi.quantity, 
        fi.unit, 
        fi.updated_at,
        pc.canonical_name,
        pc.category
      FROM fridge_inventory fi
      JOIN product_catalog pc ON fi.product_id = pc.id
      WHERE fi.date_str = ?
      ORDER BY fi.expiry_date ASC, pc.canonical_name ASC
    ''', [targetDate]);

    return maps.map((map) => InventoryItem.fromMap(map)).toList();
  }

  /// Restock logic with Smart Reconciliation:
  /// Preserves existing expiry_date and added_date if product already existed in inventory,
  /// otherwise calculates expiry_date using catalog default shelf life.
  Future<void> applyScanRestock(List<DetectedItem> confirmedItems, String targetDateStr) async {
    final db = await dbHelper.database;
    final now = DateTime.now().toIso8601String();
    final targetDateTime = DateTime.parse(targetDateStr);

    final resolvedProducts = <ProductCatalogItem>[];
    for (final item in confirmedItems) {
      final catalogItem = await catalogRepository.createOrGetProduct(
        item.rawName,
        'Прочее',
        item.unit,
      );
      resolvedProducts.add(catalogItem);
    }

    await db.transaction((txn) async {
      for (var i = 0; i < confirmedItems.length; i++) {
        final item = confirmedItems[i];
        final catalogItem = resolvedProducts[i];
        final productId = catalogItem.id;

        // Check for existing item on target date
        final List<Map<String, dynamic>> existingOnTargetDate = await txn.query(
          'fridge_inventory',
          where: 'product_id = ? AND date_str = ?',
          whereArgs: [productId, targetDateStr],
        );

        // Check for previous record of this product to reconcile expiry_date
        final List<Map<String, dynamic>> previousRecord = await txn.query(
          'fridge_inventory',
          where: 'product_id = ?',
          whereArgs: [productId],
          orderBy: 'updated_at DESC',
          limit: 1,
        );

        String finalExpiryDateStr;
        String finalAddedDateStr;

        if (previousRecord.isNotEmpty && previousRecord.first['expiry_date'] != null) {
          // Smart Reconciliation: Keep existing dates!
          finalExpiryDateStr = previousRecord.first['expiry_date'] as String;
          finalAddedDateStr = previousRecord.first['added_date'] as String? ?? targetDateStr;
        } else {
          // New product: compute expiry date from default shelf life
          finalAddedDateStr = targetDateStr;
          final computedExpiry = targetDateTime.add(Duration(days: catalogItem.defaultShelfLifeDays));
          finalExpiryDateStr = computedExpiry.toIso8601String().split('T')[0];
        }

        if (existingOnTargetDate.isNotEmpty) {
          final existingId = existingOnTargetDate.first['id'] as String;
          await txn.update(
            'fridge_inventory',
            {
              'quantity': item.quantity,
              'unit': item.unit,
              'expiry_date': finalExpiryDateStr,
              'added_date': finalAddedDateStr,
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
              'expiry_date': finalExpiryDateStr,
              'added_date': finalAddedDateStr,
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
    DateTime? expiryDate,
  }) async {
    final catalogItem = await catalogRepository.createOrGetProduct(
      rawName,
      category,
      unit,
    );

    final db = await dbHelper.database;
    final now = DateTime.now().toIso8601String();
    final targetDateTime = DateTime.parse(dateStr);

    final existing = await db.query(
      'fridge_inventory',
      where: 'product_id = ? AND date_str = ?',
      whereArgs: [catalogItem.id, dateStr],
    );

    // Smart Reconciliation check if expiryDate not explicitly provided
    String finalExpiryDateStr;
    String finalAddedDateStr = dateStr;

    if (expiryDate != null) {
      finalExpiryDateStr = expiryDate.toIso8601String().split('T')[0];
    } else {
      final previousRecord = await db.query(
        'fridge_inventory',
        where: 'product_id = ?',
        whereArgs: [catalogItem.id],
        orderBy: 'updated_at DESC',
        limit: 1,
      );

      if (previousRecord.isNotEmpty && previousRecord.first['expiry_date'] != null) {
        finalExpiryDateStr = previousRecord.first['expiry_date'] as String;
        finalAddedDateStr = previousRecord.first['added_date'] as String? ?? dateStr;
      } else {
        final computedExpiry = targetDateTime.add(Duration(days: catalogItem.defaultShelfLifeDays));
        finalExpiryDateStr = computedExpiry.toIso8601String().split('T')[0];
      }
    }

    if (existing.isNotEmpty) {
      final existingId = existing.first['id'] as String;
      final currentQty = (existing.first['quantity'] as num).toDouble();
      await db.update(
        'fridge_inventory',
        {
          'quantity': currentQty + quantity,
          'unit': unit,
          'expiry_date': finalExpiryDateStr,
          'added_date': finalAddedDateStr,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [existingId],
      );
    } else {
      final invId = 'inv_${DateTime.now().microsecondsSinceEpoch}';
      final insertValues = {
        'id': invId,
        'product_id': catalogItem.id,
        'date_str': dateStr,
        'expiry_date': finalExpiryDateStr,
        'added_date': finalAddedDateStr,
        'quantity': quantity,
        'unit': unit,
        'updated_at': now,
      };

      try {
        await db.insert('fridge_inventory', insertValues);
      } catch (e) {
        if (e.toString().contains('UNIQUE constraint failed')) {
          await db.execute('DROP TABLE IF EXISTS fridge_inventory');
          await db.execute('''
            CREATE TABLE fridge_inventory (
              id TEXT PRIMARY KEY,
              product_id TEXT NOT NULL,
              date_str TEXT NOT NULL,
              expiry_date TEXT NOT NULL,
              added_date TEXT NOT NULL,
              quantity REAL NOT NULL,
              unit TEXT NOT NULL,
              updated_at TEXT NOT NULL,
              FOREIGN KEY (product_id) REFERENCES product_catalog (id) ON DELETE CASCADE
            )
          ''');
          await db.insert('fridge_inventory', insertValues);
        } else {
          rethrow;
        }
      }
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

  Future<void> updateItemExpiryDate(String inventoryId, DateTime newExpiryDate) async {
    final db = await dbHelper.database;
    await db.update(
      'fridge_inventory',
      {
        'expiry_date': newExpiryDate.toIso8601String().split('T')[0],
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
