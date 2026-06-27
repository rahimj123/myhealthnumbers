# Privacy Policy

MyHealthNumbers is a local-first app. Health data is stored on the user's device and is not transmitted to external servers unless the user explicitly enables a cloud feature.

## OCR and Health Data

- Default OCR uses on-device Google ML Kit Text Recognition.
- OCR happens locally and offline whenever possible.
- MinerU and InternVL3-8B are not included in the Android app and do not run on the phone.
- Future MinerU or InternVL document extraction adapters are optional remote/server features only.
- Any remote OCR or document extraction fallback is opt-in only and must be explicitly enabled by the user.
- Health data is never sent externally without explicit consent.
- HOMA-IR, TG/HDL ratio, BMI, trends, flags, and charts are calculated locally with deterministic Flutter/Dart code.

## Storage and Encryption

- Local data is stored in an encrypted SQLite database.
- Backup exports use AES-256 encrypted `.myhealthbackup` files.
- Secrets such as PINs and biometric settings are stored in `flutter_secure_storage`.
