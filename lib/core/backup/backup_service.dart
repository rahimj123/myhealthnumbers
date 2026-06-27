import 'dart:convert';
import 'dart:io';
import 'package:encrypt/encrypt.dart';
import '../constants/paths.dart';

class BackupService {
  final int schemaVersion = 1;
  final Encrypter _encrypter;
  final IV _iv;

  BackupService()
      : _encrypter = Encrypter(AES(Key.fromLength(32), mode: AESMode.cbc)),
        _iv = IV.fromLength(16);

  String exportBackup(Map<String, dynamic> payload) {
    final archive = {
      'schemaVersion': schemaVersion,
      'exportDate': DateTime.now().toIso8601String(),
      'reports': payload['reports'] ?? [],
      'readings': payload['readings'] ?? [],
      'calculatedReadings': payload['calculatedReadings'] ?? [],
      'reminders': payload['reminders'] ?? [],
      'settings': payload['settings'] ?? [],
    };
    final jsonString = jsonEncode(archive);
    return _encrypter.encrypt(jsonString, iv: _iv).base64;
  }

  Map<String, dynamic> importBackup(String encryptedData) {
    final decrypted = _encrypter.decrypt64(encryptedData, iv: _iv);
    return jsonDecode(decrypted) as Map<String, dynamic>;
  }

  File backupFile(String directory) {
    return File('$directory/${Paths.backupExtension}');
  }
}
