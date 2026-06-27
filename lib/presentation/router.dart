import 'package:go_router/go_router.dart';
import '../features/ocr/ocr_screen.dart';
import '../features/ecg/ecg_screen.dart';
import '../features/glossary/glossary_screen.dart';
import '../features/biomarkers/biomarker_review_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/reports/add_report_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/trends/trends_screen.dart';
import '../features/reminders/reminders_screen.dart';
import '../features/backup/backup_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/settings/api_consent_screen.dart';
import 'home_screen.dart';
import 'splash_screen.dart';

final router = GoRouter(
  // Start at /splash; SplashScreen calls context.go('/') when animation ends.
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: '/',
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: '/ocr',
      builder: (context, state) => const OcrScreen(),
    ),
    GoRoute(
      path: '/add-report',
      builder: (context, state) => const AddReportScreen(),
    ),
    GoRoute(
      path: '/biomarker-review',
      builder: (context, state) => BiomarkerReviewScreen(initialText: state.extra as String?),
    ),
    GoRoute(
      path: '/dashboard',
      builder: (context, state) => const DashboardScreen(),
    ),
    GoRoute(
      path: '/reports',
      builder: (context, state) => const ReportsScreen(),
    ),
    GoRoute(
      path: '/trends',
      builder: (context, state) => const TrendsScreen(),
    ),
    GoRoute(
      path: '/reminders',
      builder: (context, state) => const RemindersScreen(),
    ),
    GoRoute(
      path: '/backup',
      builder: (context, state) => const BackupScreen(),
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      path: '/ecg',
      builder: (context, state) => EcgScreen(initialOcrText: state.extra as String?),
    ),
    GoRoute(
      path: '/glossary',
      builder: (context, state) => const GlossaryScreen(),
    ),
    GoRoute(
      path: '/api-consent',
      builder: (context, state) => const ApiConsentScreen(),
    ),
  ],
);
