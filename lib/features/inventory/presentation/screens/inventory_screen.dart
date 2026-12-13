import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../../core/utils/error_dialog.dart';
import '../../../scan/domain/models/detected_item.dart';
import '../../../scan/presentation/providers/scan_provider.dart';
import '../../../scan/presentation/screens/scan_review_screen.dart';
import '../../../scan/presentation/widgets/item_edit_dialog.dart';
import '../providers/inventory_provider.dart';
import '../../domain/models/inventory_item.dart';
import '../widgets/date_selector_header.dart';

class InventoryScreen extends StatelessWidget {
  const InventoryScreen({super.key});

  Future<void> _showScanSourceBottomSheet(
    BuildContext context,
    ScanProvider scanProvider,
  ) async {
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Выберите источник фото',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.camera_alt, color: Colors.deepPurple),
                title: const Text('Сделать фото (Камера)'),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library, color: Colors.deepPurple),
                title: const Text('Выбрать из галереи'),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source != null && context.mounted) {
      final imagePath = await scanProvider.pickImage(source);
      if (imagePath != null && context.mounted) {
        final success = await scanProvider.processImage(imagePath);
        if (success && context.mounted) {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ScanReviewScreen()),
          );
        } else if (!success && context.mounted) {
          showUniversalErrorDialog(
            context,
            title: 'Ошибка доступа к нейросети',
            message: scanProvider.errorMessage ?? 'Не удалось получить доступ к нейросети.',
          );
        }
      }
    }
  }

  Future<void> _addManualItem(BuildContext context, InventoryProvider invProvider) async {
    final newItem = await showDialog<DetectedItem>(
      context: context,
      builder: (ctx) => const ItemEditDialog(),
    );
    if (newItem != null) {
      await invProvider.addManualItem(
        rawName: newItem.rawName,
        quantity: newItem.quantity,
        unit: newItem.unit,
        expiryDate: newItem.expiryDate,
      );
    }
  }

  Widget _buildExpiryBadge(BuildContext context, InventoryItem item) {
    final days = item.daysUntilExpiry;
    Color color;
    String text;

    if (item.isExpired) {
      color = Colors.red;
      text = 'Просрочено (${item.expiryDate.day.toString().padLeft(2, '0')}.${item.expiryDate.month.toString().padLeft(2, '0')})';
    } else if (days == 0) {
      color = Colors.deepOrange;
      text = 'Срок истекает сегодня!';
    } else if (days == 1) {
      color = Colors.orange;
      text = 'Испортится завтра';
    } else if (item.isExpiringSoon) {
      color = Colors.amber.shade800;
      text = 'Испортится через $days дн.';
    } else {
      color = Colors.green;
      text = 'Годен до ${item.expiryDate.day.toString().padLeft(2, '0')}.${item.expiryDate.month.toString().padLeft(2, '0')}';
    }

    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inventoryProvider = context.watch<InventoryProvider>();
    final scanProvider = context.read<ScanProvider>();

    final dateLabel = InventoryProvider.formatDateLabel(inventoryProvider.selectedDate);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Мой Холодильник'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Добавить продукт вручную',
            onPressed: () => _addManualItem(context, inventoryProvider),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => inventoryProvider.loadInventory(),
          ),
        ],
      ),
      body: Column(
        children: [
          DateSelectorHeader(
            selectedDate: inventoryProvider.selectedDate,
            onDateSelected: (date) => inventoryProvider.setSelectedDate(date),
          ),
          Expanded(
            child: GestureDetector(
              onHorizontalDragEnd: (details) {
                if (details.primaryVelocity != null) {
                  if (details.primaryVelocity! < -200) {
                    inventoryProvider.nextDay();
                  } else if (details.primaryVelocity! > 200) {
                    inventoryProvider.previousDay();
                  }
                }
              },
              child: RefreshIndicator(
                onRefresh: () => inventoryProvider.loadInventory(),
                child: inventoryProvider.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : inventoryProvider.errorMessage != null
                        ? Center(
                            child: Text(
                              inventoryProvider.errorMessage!,
                              style: const TextStyle(color: Colors.red),
                            ),
                          )
                        : inventoryProvider.items.isEmpty
                            ? Center(
                                child: SingleChildScrollView(
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  child: Padding(
                                    padding: const EdgeInsets.all(32.0),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(Icons.kitchen_outlined, size: 80, color: Colors.grey),
                                        const SizedBox(height: 16),
                                        Text(
                                          'На $dateLabel нет продуктов',
                                          style: const TextStyle(fontSize: 18, color: Colors.grey, fontWeight: FontWeight.bold),
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 8),
                                        const Text(
                                          'Нажмите + или загрузите снимки холодильника, чтобы занести продукты',
                                          style: TextStyle(fontSize: 14, color: Colors.grey),
                                          textAlign: TextAlign.center,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.all(12),
                                itemCount: inventoryProvider.items.length,
                                itemBuilder: (context, index) {
                                  final item = inventoryProvider.items[index];
                                  return Card(
                                    margin: const EdgeInsets.symmetric(vertical: 6),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: ListTile(
                                      leading: CircleAvatar(
                                        backgroundColor: Colors.deepPurple.shade50,
                                        child: Text(
                                          item.productName.isNotEmpty
                                              ? item.productName[0].toUpperCase()
                                              : '?',
                                          style: const TextStyle(
                                            color: Colors.deepPurple,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      title: Text(
                                        item.productName,
                                        style: const TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                      subtitle: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('Категория: ${item.category}'),
                                          _buildExpiryBadge(context, item),
                                        ],
                                      ),
                                      isThreeLine: true,
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: const Icon(Icons.remove_circle_outline),
                                            onPressed: () {
                                              inventoryProvider.updateQuantity(
                                                item.id,
                                                item.quantity - 1,
                                              );
                                            },
                                          ),
                                          Text(
                                            '${item.quantity.toStringAsFixed(item.quantity % 1 == 0 ? 0 : 1)} ${item.unit}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.add_circle_outline),
                                            onPressed: () {
                                              inventoryProvider.updateQuantity(
                                                item.id,
                                                item.quantity + 1,
                                              );
                                            },
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.delete, color: Colors.redAccent, size: 20),
                                            onPressed: () {
                                              inventoryProvider.removeItem(item.id);
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showScanSourceBottomSheet(context, scanProvider),
        icon: const Icon(Icons.camera_alt),
        label: const Text('Сканировать'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
    );
  }
}
