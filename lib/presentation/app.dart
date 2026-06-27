import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'router.dart';
import 'theme.dart';
import 'lock_screen.dart';
import '../core/security/app_lock.dart';

class MyHealthNumbersApp extends ConsumerWidget {
  const MyHealthNumbersApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locked = ref.watch(appLockProvider);

    return Listener(
      onPointerDown: (_) => ref.read(appLockProvider.notifier).resetTimer(),
      child: MaterialApp.router(
        title: 'My Health Numbers',
        debugShowCheckedModeBanner: false,
        theme: myHealthTheme,
        routerConfig: router,
        builder: (context, child) {
          if (locked) {
            return const LockScreen();
          }
          return child!;
        },
      ),
    );
  }
}
