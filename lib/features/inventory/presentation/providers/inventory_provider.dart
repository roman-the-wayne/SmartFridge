import 'package:flutter/foundation.dart';
import '../../data/repositories/inventory_repository.dart';
import '../../domain/models/inventory_item.dart';
import '../../../scan/domain/models/detected_item.dart';

class InventoryProvider extends ChangeNotifier {
  final InventoryRepository _repository;

  List<InventoryItem> _items = [];
  bool _isLoading = false;
  String? _errorMessage;

  List<InventoryItem> get items => _items;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  InventoryProvider({InventoryRepository? repository})
      : _repository = repository ?? InventoryRepository() {
    loadInventory();
  }

  Future<void> loadInventory() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _items = await _repository.getInventoryItems();
    } catch (e) {
      _errorMessage = 'Ошибка загрузки инвентаря: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> applyScanRestock(List<DetectedItem> confirmedItems) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.applyScanRestock(confirmedItems);
      await loadInventory();
      return true;
    } catch (e) {
      _errorMessage = 'Ошибка при сохранении остатков: $e';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> updateQuantity(String inventoryId, double newQuantity) async {
    try {
      if (newQuantity <= 0) {
        await removeItem(inventoryId);
      } else {
        await _repository.updateItemQuantity(inventoryId, newQuantity);
        await loadInventory();
      }
    } catch (e) {
      _errorMessage = 'Ошибка при изменении количества: $e';
      notifyListeners();
    }
  }

  Future<void> removeItem(String inventoryId) async {
    try {
      await _repository.deleteItem(inventoryId);
      await loadInventory();
    } catch (e) {
      _errorMessage = 'Ошибка удаления товара: $e';
      notifyListeners();
    }
  }
}
