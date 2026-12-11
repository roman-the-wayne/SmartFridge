import '../../../../core/database/database_helper.dart';
import '../../../../core/network/deepseek_service.dart';
import '../../../catalog/data/repositories/catalog_repository.dart';
import '../../domain/models/detected_item.dart';
import '../../domain/models/scan_record.dart';

class ScanRepository {
  final DatabaseHelper dbHelper;
  final DeepSeekService deepSeekService;
  final CatalogRepository catalogRepository;

  ScanRepository({
    DatabaseHelper? dbHelper,
    DeepSeekService? deepSeekService,
    CatalogRepository? catalogRepository,
  })  : dbHelper = dbHelper ?? DatabaseHelper.instance,
        deepSeekService = deepSeekService ?? DeepSeekService(),
        catalogRepository = catalogRepository ?? CatalogRepository();

  Future<ScanRecord> processImage(String imagePath) async {
    final db = await dbHelper.database;
    final scanId = 'scan_${DateTime.now().millisecondsSinceEpoch}';
    final now = DateTime.now();

    // 1. Create scan entry
    final scanRecord = ScanRecord(
      id: scanId,
      imagePath: imagePath,
      status: ScanStatus.processing,
      createdAt: now,
    );
    await db.insert('scans', scanRecord.toMap());

    try {
      // 2. Call VLM (DeepSeek)
      final rawItems = await deepSeekService.analyzeFridgeImage(imagePath);

      // 3. Process & Match with Catalog
      final List<DetectedItem> detectedItems = [];
      for (int i = 0; i < rawItems.length; i++) {
        final raw = rawItems[i];
        final itemId = 'item_${scanId}_$i';

        final item = DetectedItem.fromJson(raw, scanId, itemId);
        final matchedCatalog = await catalogRepository.matchProductByRawName(item.rawName);

        if (matchedCatalog != null) {
          item.matchedProductId = matchedCatalog.id;
          item.matchedProductName = matchedCatalog.canonicalName;
          if (item.unit == 'шт' && matchedCatalog.defaultUnit.isNotEmpty) {
            item.unit = matchedCatalog.defaultUnit;
          }
        }

        detectedItems.add(item);

        // Save scan item
        await db.insert('scan_items', item.toMap());
      }

      // 4. Update scan status
      await db.update(
        'scans',
        {'status': ScanStatus.pendingConfirmation.name},
        where: 'id = ?',
        whereArgs: [scanId],
      );

      return ScanRecord(
        id: scanId,
        imagePath: imagePath,
        status: ScanStatus.pendingConfirmation,
        createdAt: now,
        items: detectedItems,
      );
    } catch (e) {
      await db.update(
        'scans',
        {'status': ScanStatus.failed.name},
        where: 'id = ?',
        whereArgs: [scanId],
      );
      rethrow;
    }
  }

  Future<void> markScanApplied(String scanId) async {
    final db = await dbHelper.database;
    await db.update(
      'scans',
      {'status': ScanStatus.applied.name},
      where: 'id = ?',
      whereArgs: [scanId],
    );
  }
}
