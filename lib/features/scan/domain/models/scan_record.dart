import 'detected_item.dart';

enum ScanStatus { processing, pendingConfirmation, applied, failed }

class ScanRecord {
  final String id;
  final String imagePath;
  final ScanStatus status;
  final DateTime createdAt;
  final List<DetectedItem> items;

  ScanRecord({
    required this.id,
    required this.imagePath,
    required this.status,
    required this.createdAt,
    this.items = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'image_path': imagePath,
      'status': status.name,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ScanRecord.fromMap(Map<String, dynamic> map, {List<DetectedItem> items = const []}) {
    return ScanRecord(
      id: map['id'] as String,
      imagePath: map['image_path'] as String,
      status: ScanStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => ScanStatus.pendingConfirmation,
      ),
      createdAt: DateTime.parse(map['created_at'] as String),
      items: items,
    );
  }
}
