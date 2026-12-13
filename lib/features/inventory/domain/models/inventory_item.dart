class InventoryItem {
  final String id;
  final String productId;
  final String productName;
  final String category;
  final String dateStr;
  final DateTime expiryDate;
  final DateTime addedDate;
  final double quantity;
  final String unit;
  final DateTime updatedAt;

  InventoryItem({
    required this.id,
    required this.productId,
    required this.productName,
    required this.category,
    required this.dateStr,
    required this.expiryDate,
    required this.addedDate,
    required this.quantity,
    required this.unit,
    required this.updatedAt,
  });

  int get daysUntilExpiry {
    final today = DateTime.now();
    final current = DateTime(today.year, today.month, today.day);
    final exp = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
    return exp.difference(current).inDays;
  }

  bool get isExpired => daysUntilExpiry < 0;
  bool get isExpiringSoon => daysUntilExpiry >= 0 && daysUntilExpiry <= 2;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'product_id': productId,
      'date_str': dateStr,
      'expiry_date': expiryDate.toIso8601String().split('T')[0],
      'added_date': addedDate.toIso8601String().split('T')[0],
      'quantity': quantity,
      'unit': unit,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory InventoryItem.fromMap(Map<String, dynamic> map) {
    final now = DateTime.now();
    final dateStr = map['date_str'] as String? ?? now.toIso8601String().split('T')[0];

    return InventoryItem(
      id: map['id'] as String,
      productId: map['product_id'] as String,
      productName: map['canonical_name'] as String? ?? 'Неизвестный продукт',
      category: map['category'] as String? ?? 'Прочее',
      dateStr: dateStr,
      expiryDate: map['expiry_date'] != null
          ? DateTime.parse(map['expiry_date'] as String)
          : now.add(const Duration(days: 7)),
      addedDate: map['added_date'] != null
          ? DateTime.parse(map['added_date'] as String)
          : now,
      quantity: (map['quantity'] as num?)?.toDouble() ?? 1.0,
      unit: map['unit'] as String? ?? 'шт',
      updatedAt: map['updated_at'] != null ? DateTime.parse(map['updated_at'] as String) : now,
    );
  }

  InventoryItem copyWith({
    String? id,
    String? productId,
    String? productName,
    String? category,
    String? dateStr,
    DateTime? expiryDate,
    DateTime? addedDate,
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
      expiryDate: expiryDate ?? this.expiryDate,
      addedDate: addedDate ?? this.addedDate,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
