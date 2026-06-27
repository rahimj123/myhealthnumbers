# MyHealthNumbers Clean Architecture Scaffold

This workspace implements a Flutter-ready clean architecture layout with the following layers:

- `presentation/` — UI and routing entry points
- `domain/` — business rules, entities, models, and use cases
- `data/` — persistence and implementation details
- `core/` — shared services, encryption, DI, and cross-cutting concerns
- `features/` — feature modules for dashboard, reports, OCR, biomarkers, reminders, backup, settings

## Key systems

- Riverpod for state management
- GetIt + Injectable for dependency injection
- SQLCipher-encrypted local storage via `sqflite_sqlcipher`
- AES-256 encrypted backup export files
- Secure credential storage with `flutter_secure_storage`
- Biometric and PIN lock support
- Google ML Kit Text Recognition as the default on-device Android OCR engine

## OCR and AI Architecture

The Android app is local-first. Document text extraction defaults to `GoogleMlKitOcrProvider`, which runs on-device through Google ML Kit. MinerU and InternVL3-8B are not bundled, loaded, or executed inside the Android app.

The OCR module includes provider interfaces for future optional document extraction services such as MinerU or InternVL. Those providers are remote/server extension points only and must require explicit user opt-in before any document data leaves the device.

Health calculations and charts are deterministic Flutter/Dart code. Derived values such as HOMA-IR, TG/HDL ratio, BMI, trend charts, and status flags must not depend on AI model output.

## Backup format

Backups are exported as `.myhealthbackup` files containing an encrypted JSON archive.

Example schema:

```json
{
  "schemaVersion": 1,
  "exportDate": "",
  "reports": [],
  "readings": [],
  "calculatedReadings": [],
  "reminders": [],
  "settings": []
}
```
