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

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 2,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      final todayStr = DateTime.now().toIso8601String().split('T')[0];
      await db.execute('''
        ALTER TABLE fridge_inventory ADD COLUMN date_str TEXT NOT NULL DEFAULT '$todayStr'
      ''');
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
        quantity REAL NOT NULL,
        unit TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (product_id) REFERENCES product_catalog (id) ON DELETE CASCADE
      )
    ''');;

    // Seed default product catalog
    await _seedDefaultCatalog(db);
  }

  Future<void> _seedDefaultCatalog(Database db) async {
    final defaultProducts = [
      {'id': 'prod_milk', 'canonical_name': 'Молоко', 'category': 'Молочные продукты', 'default_unit': 'л'},
      {'id': 'prod_eggs', 'canonical_name': 'Яйца', 'category': 'Молочные продукты', 'default_unit': 'шт'},
      {'id': 'prod_cheese', 'canonical_name': 'Сыр', 'category': 'Молочные продукты', 'default_unit': 'г'},
      {'id': 'prod_butter', 'canonical_name': 'Сливочное масло', 'category': 'Молочные продукты', 'default_unit': 'уп'},
      {'id': 'prod_apples', 'canonical_name': 'Яблоки', 'category': 'Фрукты', 'default_unit': 'шт'},
      {'id': 'prod_tomatoes', 'canonical_name': 'Помидоры', 'category': 'Овощи', 'default_unit': 'шт'},
      {'id': 'prod_cucumbers', 'canonical_name': 'Огурцы', 'category': 'Овощи', 'default_unit': 'шт'},
      {'id': 'prod_sausage', 'canonical_name': 'Колбаса', 'category': 'Мясо', 'default_unit': 'уп'},
      {'id': 'prod_juice', 'canonical_name': 'Сок', 'category': 'Напитки', 'default_unit': 'л'},
      {'id': 'prod_water', 'canonical_name': 'Вода', 'category': 'Напитки', 'default_unit': 'л'},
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
