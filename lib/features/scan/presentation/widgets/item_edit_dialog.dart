import 'package:flutter/material.dart';
import '../../domain/models/detected_item.dart';

class ItemEditDialog extends StatefulWidget {
  final DetectedItem? item;

  const ItemEditDialog({super.key, this.item});

  @override
  State<ItemEditDialog> createState() => _ItemEditDialogState();
}

class _ItemEditDialogState extends State<ItemEditDialog> {
  late TextEditingController _nameController;
  late TextEditingController _quantityController;
  late String _selectedUnit;
  String? _nameError;

  final List<String> _units = ['шт', 'л', 'г', 'кг', 'уп', 'мл'];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.item?.rawName ?? '');
    _quantityController = TextEditingController(
      text: widget.item != null ? widget.item!.quantity.toString() : '1.0',
    );
    _selectedUnit = (widget.item != null && _units.contains(widget.item!.unit))
        ? widget.item!.unit
        : 'шт';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.item != null;

    return AlertDialog(
      title: Text(isEditing ? 'Редактировать продукт' : 'Добавить продукт'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Название продукта',
                border: const OutlineInputBorder(),
                errorText: _nameError,
              ),
              onChanged: (_) {
                if (_nameError != null) {
                  setState(() => _nameError = null);
                }
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _quantityController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Количество',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                DropdownButton<String>(
                  value: _selectedUnit,
                  items: _units.map((unit) {
                    return DropdownMenuItem(
                      value: unit,
                      child: Text(unit),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedUnit = val;
                      });
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        ElevatedButton(
          onPressed: () {
            final name = _nameController.text.trim();
            final qty = double.tryParse(_quantityController.text) ?? 1.0;

            if (name.isEmpty) {
              setState(() => _nameError = 'Введите название продукта');
              return;
            }

            if (isEditing) {
              final updated = widget.item!.copyWith(
                rawName: name,
                quantity: qty,
                unit: _selectedUnit,
              );
              Navigator.of(context).pop(updated);
            } else {
              final newItem = DetectedItem(
                id: 'new_${DateTime.now().millisecondsSinceEpoch}',
                scanId: 'manual',
                rawName: name,
                quantity: qty,
                unit: _selectedUnit,
                confidence: 1.0,
              );
              Navigator.of(context).pop(newItem);
            }
          },
          child: const Text('Сохранить'),
        ),
      ],
    );
  }
}
