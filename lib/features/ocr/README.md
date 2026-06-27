# OCR Feature

This module contains the OCR abstraction and provider implementations.

- `OcrProvider` — abstract interface for OCR engines
- `GoogleMlKitOcrProvider` — on-device default provider
- `MockOcrProvider` — test provider for unit tests
- `OptionalMistralOcrProvider` — placeholder for future cloud fallback
- `DocumentExtractionProvider` — future optional document extraction interface
- `MinerUDocumentExtractionProvider` — remote/server placeholder; not bundled or run on Android
- `InternVlDocumentExtractionProvider` — remote/server placeholder; not bundled or run on Android
- `OcrManager` — coordinates tiered OCR execution and opt-in fallback logic

Default Android OCR must remain Google ML Kit. MinerU and InternVL3-8B are extension points for future opt-in remote extraction only; deterministic health calculations and charts stay in Flutter/Dart services and widgets.
