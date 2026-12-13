import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../inventory/presentation/providers/inventory_provider.dart';
import '../../domain/models/detected_item.dart';
import '../providers/scan_provider.dart';
import '../widgets/item_edit_dialog.dart';

class ScanReviewScreen extends StatelessWidget {
  const ScanReviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scanProvider = context.watch<ScanProvider>();
    final invProvider = context.watch<InventoryProvider>();
    final scan = scanProvider.currentScan;
    final items = scanProvider.reviewItems;
    final dateLabel = InventoryProvider.formatDateLabel(invProvider.selectedDate);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Результат сканирования'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Добавить вручную',
            onPressed: () async {
              final newItem = await showDialog<DetectedItem>(
                context: context,
                builder: (ctx) => const ItemEditDialog(),
              );
              if (newItem != null) {
                scanProvider.addReviewItem(newItem);
              }
            },
          ),
        ],
      ),
      body: scanProvider.isProcessing
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('DeepSeek распознаёт продукты на фото...'),
                ],
              ),
            )
          : Column(
              children: [
                if (scanProvider.errorMessage != null)
                  Container(
                    width: double.infinity,
                    color: Colors.red.shade50,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: Colors.red),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            scanProvider.errorMessage!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (scan != null && File(scan.imagePath).existsSync())
                  Container(
                    height: 180,
                    width: double.infinity,
                    margin: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      image: DecorationImage(
                        image: FileImage(File(scan.imagePath)),
                        fit: BoxFit.cover,
                      ),
                    ),
                  )
                else
                  Container(
                    height: 100,
                    margin: const EdgeInsets.all(12),
                    color: Colors.grey.shade200,
                    child: const Center(
                      child: Icon(Icons.kitchen, size: 48, color: Colors.grey),
                    ),
                  ),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Найдено продуктов: ${items.length}',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      Text(
                        'Дата: $dateLabel',
                        style: const TextStyle(color: Colors.deepPurple, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: items.isEmpty
                      ? const Center(
                          child: Text('Продукты не найдены. Нажмите +, чтобы добавить вручную.'),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: items.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = items[index];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                item.rawName,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (item.matchedProductName != null)
                                    Text('Каталог: ${item.matchedProductName}'),
                                  if (item.expiryDate != null)
                                    Text(
                                      'Годен до: ${item.expiryDate!.day.toString().padLeft(2, '0')}.${item.expiryDate!.month.toString().padLeft(2, '0')}.${item.expiryDate!.year}',
                                      style: const TextStyle(color: Colors.deepPurple, fontSize: 12, fontWeight: FontWeight.w500),
                                    ),
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.remove_circle_outline),
                                    onPressed: () {
                                      if (item.quantity > 1) {
                                        scanProvider.updateReviewItem(
                                          index,
                                          item.copyWith(quantity: item.quantity - 1),
                                        );
                                      } else {
                                        scanProvider.removeReviewItem(index);
                                      }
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
                                      scanProvider.updateReviewItem(
                                        index,
                                        item.copyWith(quantity: item.quantity + 1),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.edit, size: 20),
                                    onPressed: () async {
                                      final updated = await showDialog<DetectedItem>(
                                        context: context,
                                        builder: (ctx) => ItemEditDialog(item: item),
                                      );
                                      if (updated != null) {
                                        scanProvider.updateReviewItem(index, updated);
                                      }
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                                    onPressed: () => scanProvider.removeReviewItem(index),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),

                Container(
                  padding: const EdgeInsets.all(16),
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.deepPurple,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: invProvider.isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.deepPurple,
                            ),
                          )
                        : const Icon(Icons.check),
                    label: Text(
                      'Сохранить в холодильник ($dateLabel)',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    onPressed: items.isEmpty || invProvider.isLoading
                        ? null
                        : () async {
                            final messenger = ScaffoldMessenger.of(context);
                            final navigator = Navigator.of(context);
                            final success =
                                await invProvider.applyScanRestock(items, date: invProvider.selectedDate);
                            if (success) {
                              scanProvider.resetScan();
                              navigator.pop();
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text('Инвентарь на $dateLabel успешно обновлён!'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            } else {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    invProvider.errorMessage ??
                                        'Не удалось сохранить продукты',
                                  ),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          },
                  ),
                ),
              ],
            ),
    );
  }
}
