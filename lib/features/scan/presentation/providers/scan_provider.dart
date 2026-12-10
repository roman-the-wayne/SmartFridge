import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import '../../data/repositories/scan_repository.dart';
import '../../domain/models/detected_item.dart';
import '../../domain/models/scan_record.dart';

class ScanProvider extends ChangeNotifier {
  final ScanRepository _scanRepository;
  final ImagePicker _imagePicker;

  ScanRecord? _currentScan;
  List<DetectedItem> _reviewItems = [];
  final List<DetectedItem> _manualItems = [];
  bool _isProcessing = false;
  String? _errorMessage;

  ScanRecord? get currentScan => _currentScan;
  List<DetectedItem> get reviewItems => _reviewItems;
  bool get isProcessing => _isProcessing;
  String? get errorMessage => _errorMessage;

  ScanProvider({
    ScanRepository? scanRepository,
    ImagePicker? imagePicker,
  })  : _scanRepository = scanRepository ?? ScanRepository(),
        _imagePicker = imagePicker ?? ImagePicker();

  Future<String?> pickImageFromGallery() async {
    return pickImage(ImageSource.gallery);
  }

  Future<String?> pickImageFromCamera() async {
    return pickImage(ImageSource.camera);
  }

  Future<String?> pickImage(ImageSource source) async {
    try {
      final XFile? file = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
      );
      return file?.path;
    } catch (e) {
      final sourceText = source == ImageSource.camera ? 'камеры' : 'галереи';
      _errorMessage = 'Ошибка при получении снимка с $sourceText: $e';
      notifyListeners();
      return null;
    }
  }

  Future<bool> processImage(String imagePath) async {
    _isProcessing = true;
    _errorMessage = null;
    _currentScan = null;
    _reviewItems = [];
    notifyListeners();

    try {
      final scanRecord = await _scanRepository.processImage(imagePath);
      _currentScan = scanRecord;
      _reviewItems = List.from(scanRecord.items)..addAll(_manualItems);
      _isProcessing = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Ошибка распознавания снимка: $e';
      _isProcessing = false;
      notifyListeners();
      return false;
    }
  }

  void updateReviewItem(int index, DetectedItem updatedItem) {
    if (index >= 0 && index < _reviewItems.length) {
      _reviewItems[index] = updatedItem;
      final manualIndex =
          _manualItems.indexWhere((item) => item.id == updatedItem.id);
      if (manualIndex != -1) {
        _manualItems[manualIndex] = updatedItem;
      }
      notifyListeners();
    }
  }

  void removeReviewItem(int index) {
    if (index >= 0 && index < _reviewItems.length) {
      final removed = _reviewItems.removeAt(index);
      _manualItems.removeWhere((item) => item.id == removed.id);
      notifyListeners();
    }
  }

  void addReviewItem(DetectedItem newItem) {
    _manualItems.add(newItem);
    _reviewItems.add(newItem);
    notifyListeners();
  }

  void resetScan() {
    _currentScan = null;
    _reviewItems = [];
    _manualItems.clear();
    _isProcessing = false;
    _errorMessage = null;
    notifyListeners();
  }
}
