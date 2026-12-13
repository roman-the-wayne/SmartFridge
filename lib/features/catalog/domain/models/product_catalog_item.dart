class ProductCatalogItem {
  final String id;
  final String canonicalName;
  final String category;
  final String defaultUnit;
  final int defaultShelfLifeDays;
  final DateTime createdAt;

  ProductCatalogItem({
    required this.id,
    required this.canonicalName,
    required this.category,
    required this.defaultUnit,
    this.defaultShelfLifeDays = 7,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'canonical_name': canonicalName,
      'category': category,
      'default_unit': defaultUnit,
      'default_shelf_life_days': defaultShelfLifeDays,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ProductCatalogItem.fromMap(Map<String, dynamic> map) {
    return ProductCatalogItem(
      id: map['id'] as String,
      canonicalName: map['canonical_name'] as String,
      category: map['category'] as String,
      defaultUnit: map['default_unit'] as String,
      defaultShelfLifeDays: (map['default_shelf_life_days'] as num?)?.toInt() ?? 7,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
