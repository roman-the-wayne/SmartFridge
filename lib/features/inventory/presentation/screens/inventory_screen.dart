import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../../core/utils/error_dialog.dart';
import '../../../scan/presentation/providers/scan_provider.dart';
import '../../../scan/presentation/screens/scan_review_screen.dart';
import '../providers/inventory_provider.dart';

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
            message: scanProvider.errorMessage ?? 'Не удалось получить доступ к нейросети Gemini.',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final inventoryProvider = context.watch<InventoryProvider>();
    final scanProvider = context.read<ScanProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Мой Холодильник'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => inventoryProvider.loadInventory(),
          ),
        ],
      ),
      body: RefreshIndicator(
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
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.kitchen_outlined, size: 80, color: Colors.grey),
                            const SizedBox(height: 16),
                            const Text(
                              'Холодильник пуст',
                              style: TextStyle(fontSize: 18, color: Colors.grey),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Загрузите снимки холодильника, чтобы занести продукты',
                              style: TextStyle(fontSize: 14, color: Colors.grey),
                            ),
                          ],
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
                              subtitle: Text('Категория: ${item.category}'),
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
