import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('smart_fridge.db');
    return _database!;
  }

  static void resetDatabaseInstance() {
    _database?.close();
    _database = null;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    try {
      final db = await openDatabase(
        path,
        version: 6,
        onCreate: _createDB,
        onUpgrade: _onUpgrade,
      );
      return db;
    } catch (e) {
      try {
        await deleteDatabase(path);
      } catch (_) {}
      final db = await openDatabase(
        path,
        version: 6,
        onCreate: _createDB,
        onUpgrade: _onUpgrade,
      );
      return db;
    }
  }

  Future<void> recreateInventoryTable(Database db) async {
    final todayStr = DateTime.now().toIso8601String().split('T')[0];
    try {
      await db.execute('DROP TABLE IF EXISTS fridge_inventory_old');
      await db.execute('ALTER TABLE fridge_inventory RENAME TO fridge_inventory_old');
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
      try {
        await db.execute('''
          INSERT INTO fridge_inventory (id, product_id, date_str, expiry_date, added_date, quantity, unit, updated_at)
          SELECT id, product_id, 
                 COALESCE(date_str, '$todayStr'), 
                 COALESCE(expiry_date, '$todayStr'), 
                 COALESCE(added_date, '$todayStr'), 
                 quantity, unit, updated_at 
          FROM fridge_inventory_old
        ''');
      } catch (_) {}
      await db.execute('DROP TABLE IF EXISTS fridge_inventory_old');
    } catch (_) {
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
    }
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    final todayStr = DateTime.now().toIso8601String().split('T')[0];
    if (oldVersion < 2) {
      try {
        await db.execute('''
          ALTER TABLE fridge_inventory ADD COLUMN date_str TEXT NOT NULL DEFAULT '$todayStr'
        ''');
      } catch (_) {}
    }
    if (oldVersion < 3) {
      try {
        await db.execute('''
          ALTER TABLE product_catalog ADD COLUMN default_shelf_life_days INTEGER NOT NULL DEFAULT 7
        ''');
      } catch (_) {}
      try {
        await db.execute('''
          ALTER TABLE fridge_inventory ADD COLUMN expiry_date TEXT NOT NULL DEFAULT '$todayStr'
        ''');
      } catch (_) {}
      try {
        await db.execute('''
          ALTER TABLE fridge_inventory ADD COLUMN added_date TEXT NOT NULL DEFAULT '$todayStr'
        ''');
      } catch (_) {}
      try {
        await db.execute('''
          ALTER TABLE scan_items ADD COLUMN expiry_date TEXT
        ''');
      } catch (_) {}
    }
    if (oldVersion < 5) {
      await recreateInventoryTable(db);
      try {
        await db.execute('''
          ALTER TABLE scan_items ADD COLUMN expiry_date TEXT
        ''');
      } catch (_) {}
    }
  }

  Future<void> _createDB(Database db, int version) async {
    // 1. Product Catalog Table
    await db.execute('''
      CREATE TABLE product_catalog (
        id TEXT PRIMARY KEY,
        canonical_name TEXT NOT NULL UNIQUE,
        category TEXT NOT NULL,
        default_unit TEXT NOT NULL,
        default_shelf_life_days INTEGER NOT NULL DEFAULT 7,
        created_at TEXT NOT NULL
      )
    ''');

    // 2. Scans History Table
    await db.execute('''
      CREATE TABLE scans (
        id TEXT PRIMARY KEY,
        image_path TEXT NOT NULL,
        status TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    // 3. Scan Items Table
    await db.execute('''
      CREATE TABLE scan_items (
        id TEXT PRIMARY KEY,
        scan_id TEXT NOT NULL,
        raw_name TEXT NOT NULL,
        matched_product_id TEXT,
        quantity REAL NOT NULL,
        unit TEXT NOT NULL,
        confidence REAL NOT NULL,
        expiry_date TEXT,
        FOREIGN KEY (scan_id) REFERENCES scans (id) ON DELETE CASCADE,
        FOREIGN KEY (matched_product_id) REFERENCES product_catalog (id)
      )
    ''');

    // 4. Fridge Inventory Table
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

    // Seed default product catalog
    await _seedDefaultCatalog(db);
  }

  Future<void> _seedDefaultCatalog(Database db) async {
    final defaultProducts = [
      {'id': 'prod_milk', 'canonical_name': 'Молоко', 'category': 'Молочные продукты', 'default_unit': 'л', 'default_shelf_life_days': 5},
      {'id': 'prod_eggs', 'canonical_name': 'Яйца', 'category': 'Молочные продукты', 'default_unit': 'шт', 'default_shelf_life_days': 21},
      {'id': 'prod_cheese', 'canonical_name': 'Сыр', 'category': 'Молочные продукты', 'default_unit': 'г', 'default_shelf_life_days': 10},
      {'id': 'prod_butter', 'canonical_name': 'Сливочное масло', 'category': 'Молочные продукты', 'default_unit': 'уп', 'default_shelf_life_days': 30},
      {'id': 'prod_apples', 'canonical_name': 'Яблоки', 'category': 'Фрукты', 'default_unit': 'шт', 'default_shelf_life_days': 14},
      {'id': 'prod_tomatoes', 'canonical_name': 'Помидоры', 'category': 'Овощи', 'default_unit': 'шт', 'default_shelf_life_days': 7},
      {'id': 'prod_cucumbers', 'canonical_name': 'Огурцы', 'category': 'Овощи', 'default_unit': 'шт', 'default_shelf_life_days': 7},
      {'id': 'prod_sausage', 'canonical_name': 'Колбаса', 'category': 'Мясо', 'default_unit': 'уп', 'default_shelf_life_days': 5},
      {'id': 'prod_juice', 'canonical_name': 'Сок', 'category': 'Напитки', 'default_unit': 'л', 'default_shelf_life_days': 30},
      {'id': 'prod_water', 'canonical_name': 'Вода', 'category': 'Напитки', 'default_unit': 'л', 'default_shelf_life_days': 180},
    ];

    final now = DateTime.now().toIso8601String();
    for (final prod in defaultProducts) {
      await db.insert(
        'product_catalog',
        {
          'id': prod['id'],
          'canonical_name': prod['canonical_name'],
          'category': prod['category'],
          'default_unit': prod['default_unit'],
          'default_shelf_life_days': prod['default_shelf_life_days'],
          'created_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
    }
  }
}
