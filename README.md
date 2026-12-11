# smart_fridge

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Распознавание продуктов (DeepSeek API)

Фото холодильника анализирует `DeepSeekService`
(`lib/core/network/deepseek_service.dart`) через OpenAI-совместимый эндпоинт
`POST https://api.deepseek.com/chat/completions`. Изображение отправляется
inline как base64 data URL, ответ запрашивается в формате JSON. Режим
размышлений (`thinking`) отключён, чтобы модель не тратила лимит вывода на
chain-of-thought, поэтому `max_tokens` хватает на сам JSON.

Настройка: всё, кроме API-ключа, уже зашито в сервис по умолчанию — базовая
URL `https://api.deepseek.com` и модель `deepseek-flash` (самая дешёвая из
поддерживающих анализ изображений). Задать нужно только ключ:

```bash
flutter run --dart-define=DEEPSEEK_API_KEY=sk-...
```

| Параметр | Где задаётся | Значение по умолчанию |
| --- | --- | --- |
| API-ключ | `--dart-define=DEEPSEEK_API_KEY` | пусто (включается мок-режим) |
| Модель | `DeepSeekService.defaultModel` | `deepseek-flash` |
| Базовый URL | `DeepSeekService.defaultBaseUrl` | `https://api.deepseek.com` |

Картинки принимает только `deepseek-flash`, у `deepseek-v4-pro` зрения нет. Без
ключа приложение не падает, а возвращает демонстрационный набор продуктов.
