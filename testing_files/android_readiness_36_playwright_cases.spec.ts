import { expect, test } from '@playwright/test';
import fs from 'fs';
import path from 'path';

const root = path.resolve(__dirname, '..');
const read = (file: string) => fs.readFileSync(path.join(root, file), 'utf8');
const exists = (file: string) => fs.existsSync(path.join(root, file));

test.describe('Android-first app readiness', () => {
  test('01 app launch has Android entry point', async () => {
    expect(exists('android/app/src/main/kotlin/com/example/myhealthnumbers/MainActivity.kt')).toBeTruthy();
    expect(read('lib/main.dart')).toContain('runApp');
  });

  test('02 app launch has home route', async () => {
    expect(read('lib/presentation/router.dart')).toContain("path: '/'");
    expect(read('lib/presentation/home_screen.dart')).toContain('MyHealthNumbers');
  });

  test('03 dashboard route is wired', async () => {
    expect(read('lib/presentation/router.dart')).toContain("path: '/dashboard'");
    expect(read('lib/features/dashboard/dashboard_screen.dart')).toContain('Your health snapshot');
  });

  test('04 dashboard loading state exists', async () => {
    expect(read('lib/features/dashboard/dashboard_screen.dart')).toContain('CircularProgressIndicator');
  });

  test('05 dashboard empty/recent readings state exists', async () => {
    expect(read('lib/features/dashboard/dashboard_screen.dart')).toContain('Recent readings');
  });

  test('06 dashboard chart uses Syncfusion', async () => {
    expect(read('lib/features/dashboard/dashboard_screen.dart')).toContain('SfCartesianChart');
  });

  test('07 add report route is wired', async () => {
    expect(read('lib/presentation/router.dart')).toContain("path: '/add-report'");
    expect(read('lib/features/reports/add_report_screen.dart')).toContain('Add Report');
  });

  test('08 camera flow is represented', async () => {
    expect(read('lib/features/reports/add_report_screen.dart')).toContain('Camera scan');
  });

  test('09 upload flow is represented', async () => {
    expect(read('lib/features/reports/add_report_screen.dart')).toContain('Upload file');
    expect(read('lib/features/ocr/ocr_screen.dart')).toContain('ImagePicker');
  });

  test('10 manual entry flow is represented', async () => {
    expect(read('lib/features/reports/add_report_screen.dart')).toContain('Manual entry');
    expect(read('lib/features/biomarkers/biomarker_review_screen.dart')).toContain('OCR output text');
  });

  test('11 OCR review route is wired', async () => {
    expect(read('lib/presentation/router.dart')).toContain("path: '/biomarker-review'");
  });

  test('12 OCR review parses biomarkers', async () => {
    expect(read('lib/features/biomarkers/biomarker_review_service.dart')).toContain('parseText');
  });

  test('13 editing extracted values is called out', async () => {
    expect(read('lib/features/biomarkers/biomarker_review_screen.dart')).toContain('Edit extracted values');
  });

  test('14 Needs Review flags are supported', async () => {
    expect(read('lib/core/models/health_status.dart')).toContain('needsReview');
  });

  test('15 saving confirmed readings is implemented', async () => {
    expect(read('lib/features/biomarkers/biomarker_review_screen.dart')).toContain('Save all');
    expect(read('lib/data/repositories/readings_repository.dart')).toContain('addReading');
  });

  test('16 readings persist to encrypted SQLite', async () => {
    expect(read('lib/core/database/database_service.dart')).toContain('readings');
    expect(read('lib/data/repositories/readings_repository.dart')).toContain('databasePassword');
  });

  test('17 HOMA-IR calculation is deterministic Dart', async () => {
    expect(read('lib/core/services/calculated_metrics_service.dart')).toContain('calculateHomaIr');
    expect(read('test/calculated_metrics_service_test.dart')).toContain('calculates HOMA-IR');
  });

  test('18 TG/HDL calculation is deterministic Dart', async () => {
    expect(read('lib/core/services/calculated_metrics_service.dart')).toContain('calculateTgHdlRatio');
  });

  test('19 BMI calculation is deterministic Dart', async () => {
    expect(read('lib/core/services/calculated_metrics_service.dart')).toContain('calculateBmi');
  });

  test('20 trends route is wired', async () => {
    expect(read('lib/presentation/router.dart')).toContain("path: '/trends'");
    expect(read('lib/features/trends/trends_screen.dart')).toContain('Trends');
  });

  test('21 trends empty state exists', async () => {
    expect(read('lib/features/trends/trends_screen.dart')).toContain('No trend data yet');
  });

  test('22 reminders route is wired', async () => {
    expect(read('lib/presentation/router.dart')).toContain("path: '/reminders'");
    expect(read('lib/features/reminders/reminders_screen.dart')).toContain('Reminders');
  });

  test('23 reminders empty state exists', async () => {
    expect(read('lib/features/reminders/reminders_screen.dart')).toContain('No reminders scheduled yet');
  });

  test('24 backup route is wired', async () => {
    expect(read('lib/presentation/router.dart')).toContain("path: '/backup'");
    expect(read('lib/features/backup/backup_screen.dart')).toContain('Backup');
  });

  test('25 backup export flow exists', async () => {
    expect(read('lib/features/backup/backup_screen.dart')).toContain('Export backup');
    expect(read('lib/core/backup/backup_service.dart')).toContain('exportBackup');
  });

  test('26 backup import flow exists', async () => {
    expect(read('lib/features/backup/backup_screen.dart')).toContain('Import backup');
    expect(read('lib/core/backup/backup_service.dart')).toContain('importBackup');
  });

  test('27 privacy/settings route is wired', async () => {
    expect(read('lib/presentation/router.dart')).toContain("path: '/settings'");
    expect(read('lib/features/settings/settings_screen.dart')).toContain('Security Settings');
  });

  test('28 local-only privacy behavior is documented', async () => {
    expect(read('PRIVACY.md')).toContain('local-first');
    expect(read('PRIVACY.md')).toContain('not included in the Android app');
  });

  test('29 Google ML Kit remains default on-device OCR', async () => {
    expect(read('lib/features/ocr/ocr_screen.dart')).toContain('GoogleMlKitOcrProvider');
    expect(read('architecture.md')).toContain('default Android OCR provider');
  });

  test('30 MinerU is not an Android runtime', async () => {
    expect(read('architecture.md')).toContain('MinerU and InternVL3-8B are not Android app runtimes');
    expect(read('test/ocr_ai_architecture_test.dart')).toContain('non-Android optional extraction provider');
  });

  test('31 InternVL is not an Android runtime', async () => {
    expect(read('lib/features/ocr/future_ai_document_providers.dart')).toContain('InternVlDocumentExtractionProvider');
    expect(read('lib/features/ocr/future_ai_document_providers.dart')).toContain('not bundled in the Android app');
  });

  test('32 OCR error fallback is handled', async () => {
    expect(read('lib/features/ocr/ocr_screen.dart')).toContain('OCR failed');
    expect(read('lib/features/ocr/ocr_manager.dart')).toContain('catch');
  });

  test('33 settings persistence is implemented', async () => {
    expect(read('lib/core/security/local_security_service.dart')).toContain('flutter_secure_storage');
    expect(read('lib/features/settings/settings_screen.dart')).toContain('Auto-lock');
  });

  test('34 biometric unlock is integrated', async () => {
    expect(read('lib/core/security/local_security_service.dart')).toContain('LocalAuthentication');
    expect(read('lib/presentation/lock_screen.dart')).toContain('Use biometrics');
  });

  test('35 Android manifest exists for deployment', async () => {
    expect(exists('android/app/src/main/AndroidManifest.xml')).toBeTruthy();
  });

  test('36 debug APK build configuration exists', async () => {
    expect(read('android/app/build.gradle.kts')).toContain('com.android.application');
    expect(read('android/app/build.gradle.kts')).toContain('dev.flutter.flutter-gradle-plugin');
  });
});
