import 'package:flutter/foundation.dart';
import '../../../../core/database/database_helper.dart';
import '../../data/repositories/inventory_repository.dart';
import '../../domain/models/inventory_item.dart';
import '../../../scan/domain/models/detected_item.dart';

class InventoryProvider extends ChangeNotifier {
  final InventoryRepository _repository;

  DateTime _selectedDate = DateTime.now();
  List<InventoryItem> _items = [];
  bool _isLoading = false;
  String? _errorMessage;

  DateTime get selectedDate => _selectedDate;
  String get selectedDateStr => formatDateIso(_selectedDate);
  List<InventoryItem> get items => _items;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  InventoryProvider({InventoryRepository? repository})
      : _repository = repository ?? InventoryRepository() {
    loadInventory();
  }

  static String formatDateIso(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  static String formatDateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diffDays = target.difference(today).inDays;

    final dayMonthStr = '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}';

    if (diffDays == 0) {
      return 'Сегодня, $dayMonthStr';
    } else if (diffDays == -1) {
      return 'Вчера, $dayMonthStr';
    } else if (diffDays == 1) {
      return 'Завтра, $dayMonthStr';
    } else {
      const weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
      final weekdayStr = weekdays[date.weekday - 1];
      return '$weekdayStr, $dayMonthStr';
    }
  }

  void setSelectedDate(DateTime date) {
    final newDate = DateTime(date.year, date.month, date.day);
    if (_selectedDate.year != newDate.year ||
        _selectedDate.month != newDate.month ||
        _selectedDate.day != newDate.day) {
      _selectedDate = newDate;
      loadInventory();
    }
  }

  void previousDay() {
    setSelectedDate(_selectedDate.subtract(const Duration(days: 1)));
  }

  void nextDay() {
    setSelectedDate(_selectedDate.add(const Duration(days: 1)));
  }

  Future<void> loadInventory() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _items = await _repository.getInventoryItems(selectedDateStr);
    } catch (e) {
      if (e.toString().contains('UNIQUE constraint failed') || e.toString().contains('DatabaseException')) {
        DatabaseHelper.resetDatabaseInstance();
        try {
          _items = await _repository.getInventoryItems(selectedDateStr);
          _errorMessage = null;
        } catch (e2) {
          _errorMessage = 'Ошибка загрузки инвентаря: $e2';
        }
      } else {
        _errorMessage = 'Ошибка загрузки инвентаря: $e';
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> applyScanRestock(List<DetectedItem> confirmedItems, {DateTime? date}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final targetDateStr = date != null ? formatDateIso(date) : selectedDateStr;
      await _repository.applyScanRestock(confirmedItems, targetDateStr);
      await loadInventory();
      return true;
    } catch (e) {
      if (e.toString().contains('UNIQUE constraint failed')) {
        DatabaseHelper.resetDatabaseInstance();
        try {
          final targetDateStr = date != null ? formatDateIso(date) : selectedDateStr;
          await _repository.applyScanRestock(confirmedItems, targetDateStr);
          await loadInventory();
          return true;
        } catch (e2) {
          _errorMessage = 'Ошибка при сохранении остатков: $e2';
        }
      } else {
        _errorMessage = 'Ошибка при сохранении остатков: $e';
      }
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> addManualItem({
    required String rawName,
    required double quantity,
    required String unit,
    String category = 'Прочее',
    DateTime? expiryDate,
  }) async {
    try {
      await _repository.addOrUpdateManualItem(
        rawName: rawName,
        quantity: quantity,
        unit: unit,
        dateStr: selectedDateStr,
        category: category,
        expiryDate: expiryDate,
      );
      await loadInventory();
    } catch (e) {
      if (e.toString().contains('UNIQUE constraint failed') || e.toString().contains('DatabaseException')) {
        DatabaseHelper.resetDatabaseInstance();
        try {
          await _repository.addOrUpdateManualItem(
            rawName: rawName,
            quantity: quantity,
            unit: unit,
            dateStr: selectedDateStr,
            category: category,
            expiryDate: expiryDate,
          );
          await loadInventory();
          return;
        } catch (e2) {
          _errorMessage = 'Ошибка добавления товара: $e2';
        }
      } else {
        _errorMessage = 'Ошибка добавления товара: $e';
      }
      notifyListeners();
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

  Future<void> updateItemExpiryDate(String inventoryId, DateTime newExpiryDate) async {
    try {
      await _repository.updateItemExpiryDate(inventoryId, newExpiryDate);
      await loadInventory();
    } catch (e) {
      _errorMessage = 'Ошибка при обновлении срока годности: $e';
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
