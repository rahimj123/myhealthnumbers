import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'local_security_service.dart';

class AppLockController extends StateNotifier<bool> {
  final LocalSecurityService _security;
  Timer? _timer;
  Duration timeout;

  AppLockController(this._security, {this.timeout = const Duration(minutes: 5)}) : super(false);

  Future<void> startWatching() async {
    _timer?.cancel();
    final autoLockEnabled = await _security.isAutoLockEnabled();
    final pin = await _security.readPin();
    if (!autoLockEnabled || pin == null || pin.isEmpty) return;

    _timer = Timer(timeout, _onTimeout);
  }

  void resetTimer() {
    if (state == true) return; // already locked
    unawaited(startWatching());
  }

  void _onTimeout() {
    state = true;
  }

  Future<bool> unlockWithPin(String pin) async {
    final stored = await _security.readPin();
    if (stored != null && stored == pin) {
      state = false;
      resetTimer();
      return true;
    }
    return false;
  }

  Future<bool> canUseBiometrics() {
    return _security.canUseBiometrics();
  }

  Future<bool> unlockWithBiometrics() async {
    final authenticated = await _security.authenticateWithBiometrics();
    if (!authenticated) return false;

    state = false;
    resetTimer();
    return true;
  }

  void lock() {
    state = true;
    _timer?.cancel();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final appLockProvider = StateNotifierProvider<AppLockController, bool>((ref) {
  final svc = LocalSecurityService();
  final ctl = AppLockController(svc);
  unawaited(ctl.startWatching());
  return ctl;
});
