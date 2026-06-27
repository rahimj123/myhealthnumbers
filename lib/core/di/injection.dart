import 'package:get_it/get_it.dart';
import 'package:myhealthnumbers/features/ocr/google_mlkit_ocr_provider.dart';
import 'package:myhealthnumbers/features/ocr/mistral_ocr_provider.dart';
import 'package:myhealthnumbers/core/services/unit_conversion_service.dart';
import 'package:myhealthnumbers/core/services/calculated_metrics_service.dart';
import 'package:myhealthnumbers/core/services/health_status_engine.dart';
import 'package:myhealthnumbers/core/services/biomarker_synonym_engine.dart';
import 'package:myhealthnumbers/core/backup/backup_service.dart';
import 'package:myhealthnumbers/core/security/local_security_service.dart';

final GetIt getIt = GetIt.instance;

Future<void> configureDependencies() async {
  getIt.registerSingleton<GoogleMlKitOcrProvider>(GoogleMlKitOcrProvider());
  getIt.registerSingleton<OptionalMistralOcrProvider>(OptionalMistralOcrProvider());
  getIt.registerSingleton<UnitConversionService>(UnitConversionService());
  getIt.registerSingleton<CalculatedMetricsService>(CalculatedMetricsService());
  getIt.registerSingleton<HealthStatusEngine>(HealthStatusEngine());
  getIt.registerSingleton<BiomarkerSynonymEngine>(BiomarkerSynonymEngine());
  getIt.registerSingleton<BackupService>(BackupService());
  getIt.registerSingleton<LocalSecurityService>(LocalSecurityService());
}
