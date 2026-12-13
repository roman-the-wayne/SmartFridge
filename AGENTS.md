# AGENTS.md — Инструкции и контекст проекта для AI-агентов

Данный файл содержит вводную информацию о проекте `smart_fridge`, его архитектуре и правилах разработки. AI-агенты должны следовать этим указаниям при изменении и добавлении кода.

---

## 🚀 Обзор проекта

- **Название**: `smart_fridge`
- **Стек**: Flutter / Dart (Dart SDK `^3.14.0`, Material 3).
- **Назначение**: Приложение "Умный холодильник" для учёта продуктов в холодильнике с ИИ-распознаванием по фото через DeepSeek Vision API и локальной базой данных SQLite.

---

## 🏗 Архитектура проекта

Применяется **Feature-First Clean Architecture**:

```
lib/
├── main.dart                             # MultiProvider, ThemeData (Material 3), точечный старт
├── core/                                 # Общие сервисы и база данных
│   ├── database/database_helper.dart     # SQLite БД (sqflite) и инициализация таблиц
│   ├── network/deepseek_service.dart     # REST-клиент DeepSeek VLM (deepseek-flash)
│   └── utils/error_dialog.dart           # UI-утилиты ошибок
└── features/                             # Модули фич
    ├── catalog/                          # Справочник эталонных продуктов
    │   ├── data/repositories/catalog_repository.dart
    │   └── domain/models/product_catalog_item.dart
    ├── inventory/                        # Управление остатками в холодильнике
    │   ├── data/repositories/inventory_repository.dart
    │   ├── domain/models/inventory_item.dart
    │   └── presentation/
    │       ├── providers/inventory_provider.dart
    │       └── screens/inventory_screen.dart
    └── scan/                             # Съемка, ИИ-распознавание и проверка снимков
        ├── data/repositories/scan_repository.dart
        ├── domain/models/detected_item.dart
        ├── domain/models/scan_record.dart
        └── presentation/
            ├── providers/scan_provider.dart
            ├── screens/scan_review_screen.dart
            └── widgets/item_edit_dialog.dart
```

---

## 🗄 База данных (SQLite `smart_fridge.db`)

Таблицы управляемой базы данных (`DatabaseHelper`):
1. `product_catalog`: `id`, `canonical_name`, `category`, `default_unit`, `created_at`.
2. `scans`: `id`, `image_path`, `status`, `created_at`.
3. `scan_items`: `id`, `scan_id`, `raw_name`, `matched_product_id`, `quantity`, `unit`, `confidence`.
4. `fridge_inventory`: `id`, `product_id`, `quantity`, `unit`, `updated_at`.

> **Важно**: При добавлении/изменении полей в таблицах обязательно обновляйте версию БД (`version`) и метод `onUpgrade` в `DatabaseHelper`.

---

## 🤖 Интеграция с ИИ (DeepSeek Vision)

- **Сервис**: `DeepSeekService` (`lib/core/network/deepseek_service.dart`).
- **Модель**: `deepseek-flash` (**НЕ меняйте** на `deepseek-v4-pro` или текстовые модели, так как только `deepseek-flash` умеет работать с изображениями).
- **Формат запроса**: Inline Base64 Data URL (`image_url`), `response_format: {"type": "json_object"}`, `thinking: {"type": "disabled"}`.
- **Ключ API**: Задаётся через `--dart-define=DEEPSEEK_API_KEY=...` или файлы `.env` / `assets/env`. Если ключ отсутствует, активируется встроенный **mock-режим** (`_getMockDetectedItems()`).

---

## 🛠 Правила для AI-агентов (Coding Guidelines)

1. **Фреймворк**: Код пишется исключительно на **Flutter/Dart**. Код в папке `android/` или `ios/` трогать только при явной задаче на настройку нативных плагинов или манифеста.
2. **Управление состоянием**: Используется `provider` (`ChangeNotifierProvider`, `Consumer`, `context.read`/`context.watch`).
3. **Разделение ответственности**:
   - `domain/models`: чистые данные, сериализация (`toMap`, `fromMap`, `fromJson`).
   - `data/repositories`: запросы к БД (`sqflite`) и сети (`DeepSeekService`).
   - `presentation/providers`: управление состоянием UI, поля `isLoading` и `errorMessage`.
   - `presentation/screens/widgets`: чистое представление.
4. **Язык интерфейса**: Интерфейс и стандартные названия продуктов в каталоге — на **русском языке**.
5. **Транзакции**: Обновления остатков (`applyScanRestock`) всегда выполняются внутри `db.transaction(...)`.
