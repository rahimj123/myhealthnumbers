import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/di/injection.dart';
import 'presentation/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock to portrait for MVP (health data is vertical-scroll focused)
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  await configureDependencies();

  // MyHealthNumbersApp uses MaterialApp.router with go_router.
  // The initial route is /splash — SplashScreen calls context.go('/') on completion.
  runApp(
    const ProviderScope(
      child: MyHealthNumbersApp(),
    ),
  );
}
