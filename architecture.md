# Architecture Overview

## Layers

- `lib/core/` — shared services, security, database, constants, theme utilities
- `lib/features/` — isolated feature modules such as OCR, backup, dashboards, biomarker parsing, reminders, reports, settings, trends
- `lib/domain/` — application entities and business rules
- `lib/data/` — persistence, repositories, and data source implementations
- `lib/presentation/` — UI shell, navigation, and app bootstrapping
- `lib/shared/` — reusable widgets, models, and cross-feature services

## OCR Strategy

- Tier 1: `GoogleMlKitOcrProvider` is the default Android OCR provider. It uses Google ML Kit Text Recognition on-device.
- MinerU and InternVL3-8B are not Android app runtimes. They must not be packaged with, downloaded by, or executed inside the mobile app.
- `DocumentExtractionProvider` defines future document extraction extension points. `MinerUDocumentExtractionProvider` and `InternVlDocumentExtractionProvider` are optional remote/server adapter placeholders only.
- `OcrManager` coordinates OCR results and can support opt-in fallback behavior without changing UI code.

## Deterministic Health Logic

- Calculated values such as HOMA-IR, TG/HDL ratio, and BMI live in `CalculatedMetricsService`.
- Charts are rendered in Flutter using deterministic app data and chart widgets.
- AI providers may extract text or structured document fields after explicit opt-in, but they must not calculate health metrics, classify readings, or generate chart data.

## Security and Backup

- Local database encryption via SQLCipher
- `BackupService` exports AES-256 encrypted `.myhealthbackup` archives
- `LocalSecurityService` stores PIN and biometric settings securely

## Future Readiness

- The abstract `OcrProvider` interface enables additional providers without changing UI code
- The abstract `DocumentExtractionProvider` interface enables future optional MinerU/InternVL document extraction adapters outside the Android runtime
- The `BiomarkerSynonymEngine` and `HealthStatusEngine` centralize parsing and classification rules

## Optional Advanced Layers (future, opt-in only)

### Tier 3 — Advanced Document Extraction (local server/desktop)
- MinerU: layout-aware PDF parser; Python/Docker on user's own machine;
  user-configured REST endpoint; never internet-facing unless user sets it so.
- InternVL 1B/2B (quantized): multimodal document understanding;
  via Ollama/LMDeploy on user's desktop. InternVL3-8B is excluded.
- Both require explicit consent dialog before any data leaves the phone.

### Tier 4 — Reasoning Summary (local LLM endpoint, opt-in only)
- InternLM3 via user-configured OpenAI-compatible endpoint
  (vLLM / LMDeploy / Ollama).
- Used for plain-language summaries only. Never for OCR, calculations,
  unit conversion, risk classification, or charting.
- Disabled by default. No data sent off-device without explicit configuration.
