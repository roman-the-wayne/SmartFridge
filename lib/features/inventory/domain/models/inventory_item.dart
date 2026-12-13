class InventoryItem {
  final String id;
  final String productId;
  final String productName;
  final String category;
  final String dateStr;
  final double quantity;
  final String unit;
  final DateTime updatedAt;

  InventoryItem({
    required this.id,
    required this.productId,
    required this.productName,
    required this.category,
    required this.dateStr,
    required this.quantity,
    required this.unit,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'product_id': productId,
      'date_str': dateStr,
      'quantity': quantity,
      'unit': unit,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory InventoryItem.fromMap(Map<String, dynamic> map) {
    return InventoryItem(
      id: map['id'] as String,
      productId: map['product_id'] as String,
      productName: map['canonical_name'] as String? ?? 'Неизвестный продукт',
      category: map['category'] as String? ?? 'Прочее',
      dateStr: map['date_str'] as String? ?? DateTime.now().toIso8601String().split('T')[0],
      quantity: (map['quantity'] as num).toDouble(),
      unit: map['unit'] as String,
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  InventoryItem copyWith({
    String? id,
    String? productId,
    String? productName,
    String? category,
    String? dateStr,
    double? quantity,
    String? unit,
    DateTime? updatedAt,
  }) {
    return InventoryItem(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      category: category ?? this.category,
      dateStr: dateStr ?? this.dateStr,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
