import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:uuid/uuid.dart';

class LocalSecurityService {
  static const _pinKey = 'myhealthnumbers_pin';
  static const _biometricKey = 'myhealthnumbers_biometric_enabled';
  static const _autoLockKey = 'myhealthnumbers_auto_lock_enabled';
  static const _databasePasswordKey = 'myhealthnumbers_database_password';

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  final LocalAuthentication _localAuthentication = LocalAuthentication();
  final Uuid _uuid = const Uuid();

  Future<void> savePin(String pin) async {
    await _secureStorage.write(key: _pinKey, value: pin);
  }

  Future<String?> readPin() async {
    return _secureStorage.read(key: _pinKey);
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await _secureStorage.write(key: _biometricKey, value: enabled.toString());
  }

  Future<bool> isBiometricEnabled() async {
    final value = await _secureStorage.read(key: _biometricKey);
    return value?.toLowerCase() == 'true';
  }

  Future<void> setAutoLockEnabled(bool enabled) async {
    await _secureStorage.write(key: _autoLockKey, value: enabled.toString());
  }

  Future<bool> isAutoLockEnabled() async {
    final value = await _secureStorage.read(key: _autoLockKey);
    return value?.toLowerCase() == 'true';
  }

  Future<String> databasePassword() async {
    final existing = await _secureStorage.read(key: _databasePasswordKey);
    if (existing != null && existing.isNotEmpty) return existing;

    final generated = _uuid.v4();
    await _secureStorage.write(key: _databasePasswordKey, value: generated);
    return generated;
  }

  Future<bool> canUseBiometrics() async {
    final enabled = await isBiometricEnabled();
    if (!enabled) return false;

    try {
      final canCheckBiometrics = await _localAuthentication.canCheckBiometrics;
      final isDeviceSupported = await _localAuthentication.isDeviceSupported();
      return canCheckBiometrics && isDeviceSupported;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> authenticateWithBiometrics() async {
    if (!await canUseBiometrics()) return false;

    try {
      return _localAuthentication.authenticate(
        localizedReason: 'Unlock MyHealthNumbers',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } on PlatformException {
      return false;
    }
  }
}
