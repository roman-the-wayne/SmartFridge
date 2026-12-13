class DetectedItem {
  final String id;
  final String scanId;
  String rawName;
  String? matchedProductId;
  String? matchedProductName;
  double quantity;
  String unit;
  double confidence;
  DateTime? expiryDate;

  DetectedItem({
    required this.id,
    required this.scanId,
    required this.rawName,
    this.matchedProductId,
    this.matchedProductName,
    required this.quantity,
    required this.unit,
    this.confidence = 1.0,
    this.expiryDate,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'scan_id': scanId,
      'raw_name': rawName,
      'matched_product_id': matchedProductId,
      'quantity': quantity,
      'unit': unit,
      'confidence': confidence,
    };
  }

  factory DetectedItem.fromMap(Map<String, dynamic> map, {String? matchedProductName}) {
    return DetectedItem(
      id: map['id'] as String,
      scanId: map['scan_id'] as String,
      rawName: map['raw_name'] as String,
      matchedProductId: map['matched_product_id'] as String?,
      matchedProductName: matchedProductName,
      quantity: (map['quantity'] as num).toDouble(),
      unit: map['unit'] as String,
      confidence: (map['confidence'] as num?)?.toDouble() ?? 1.0,
      expiryDate: map['expiry_date'] != null ? DateTime.parse(map['expiry_date'] as String) : null,
    );
  }

  factory DetectedItem.fromJson(Map<String, dynamic> json, String scanId, String id) {
    return DetectedItem(
      id: id,
      scanId: scanId,
      rawName: json['raw_name']?.toString() ?? json['name']?.toString() ?? 'Неизвестный продукт',
      quantity: (json['quantity'] is num) ? (json['quantity'] as num).toDouble() : 1.0,
      unit: json['unit']?.toString() ?? 'шт',
      confidence: (json['confidence'] is num) ? (json['confidence'] as num).toDouble() : 0.9,
    );
  }

  DetectedItem copyWith({
    String? id,
    String? scanId,
    String? rawName,
    String? matchedProductId,
    String? matchedProductName,
    double? quantity,
    String? unit,
    double? confidence,
    DateTime? expiryDate,
  }) {
    return DetectedItem(
      id: id ?? this.id,
      scanId: scanId ?? this.scanId,
      rawName: rawName ?? this.rawName,
      matchedProductId: matchedProductId ?? this.matchedProductId,
      matchedProductName: matchedProductName ?? this.matchedProductName,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      confidence: confidence ?? this.confidence,
      expiryDate: expiryDate ?? this.expiryDate,
    );
  }
}
