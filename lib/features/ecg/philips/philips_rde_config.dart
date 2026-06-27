import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

// ── Configuration model ────────────────────────────────────────────────────────

/// Holds the user's opt-in configuration for the Philips RDE connection.
///
/// Stored in Android Keystore via [flutter_secure_storage] — NOT in plain
/// SharedPreferences — because the endpoint URL and auth token are considered
/// sensitive operational data under the app's privacy constraints.
///
/// A null [endpointUrl] means the network fetch path is disabled; the user
/// may still import local SCP-ECG files without a configured endpoint.
class PhilipsRdeConfig {
  /// Human-readable name of the hospital or institution.
  final String hospitalName;

  /// Base URL of the Philips DXL / RDE endpoint.
  /// e.g. "https://rde.maroondah.health.vic.gov.au/api/v1"
  /// Null if the user has not configured a network endpoint.
  final String? endpointUrl;

  /// Bearer token or API key for the RDE endpoint, if required.
  /// Stored separately in secure storage and never logged.
  final String? authToken;

  /// Whether the user has explicitly consented to this integration.
  final bool consentGiven;

  /// Timestamp of when consent was granted (UTC).
  final DateTime? consentDate;

  const PhilipsRdeConfig({
    required this.hospitalName,
    this.endpointUrl,
    this.authToken,
    required this.consentGiven,
    this.consentDate,
  });

  /// A config that represents "not set up yet".
  static const PhilipsRdeConfig empty = PhilipsRdeConfig(
    hospitalName: '',
    consentGiven: false,
  );

  bool get isNetworkEnabled =>
      consentGiven && endpointUrl != null && endpointUrl!.isNotEmpty;

  bool get isLocalFileEnabled => consentGiven;

  PhilipsRdeConfig copyWith({
    String? hospitalName,
    String? endpointUrl,
    String? authToken,
    bool? consentGiven,
    DateTime? consentDate,
  }) {
    return PhilipsRdeConfig(
      hospitalName: hospitalName ?? this.hospitalName,
      endpointUrl:  endpointUrl  ?? this.endpointUrl,
      authToken:    authToken    ?? this.authToken,
      consentGiven: consentGiven ?? this.consentGiven,
      consentDate:  consentDate  ?? this.consentDate,
    );
  }

  Map<String, dynamic> toJson() => {
    'hospitalName': hospitalName,
    'endpointUrl':  endpointUrl,
    'consentGiven': consentGiven,
    'consentDate':  consentDate?.toIso8601String(),
    // authToken deliberately excluded — stored under a separate key
  };

  factory PhilipsRdeConfig.fromJson(Map<String, dynamic> json) {
    return PhilipsRdeConfig(
      hospitalName: (json['hospitalName'] as String?) ?? '',
      endpointUrl:  json['endpointUrl'] as String?,
      consentGiven: (json['consentGiven'] as bool?) ?? false,
      consentDate:  json['consentDate'] != null
          ? DateTime.tryParse(json['consentDate'] as String)
          : null,
      // authToken loaded separately
    );
  }
}

// ── Persistence service ────────────────────────────────────────────────────────

/// Persists [PhilipsRdeConfig] using Android Keystore via [FlutterSecureStorage].
///
/// Two keys are used:
///   [_kConfigKey] — JSON blob with all fields except auth token
///   [_kAuthKey]   — raw auth token string (never in the JSON blob)
///
/// Call [clear] to revoke consent and wipe all stored data.
class PhilipsRdeConfigService {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const String _kConfigKey = 'philips_rde_config_v1';
  static const String _kAuthKey   = 'philips_rde_auth_v1';

  /// Returns the stored config, or [PhilipsRdeConfig.empty] if none.
  Future<PhilipsRdeConfig> load() async {
    try {
      final raw = await _storage.read(key: _kConfigKey);
      if (raw == null) return PhilipsRdeConfig.empty;
      final json   = jsonDecode(raw) as Map<String, dynamic>;
      final config = PhilipsRdeConfig.fromJson(json);
      final token  = await _storage.read(key: _kAuthKey);
      return config.copyWith(authToken: token);
    } catch (_) {
      return PhilipsRdeConfig.empty;
    }
  }

  /// Persists [config] to secure storage.
  Future<void> save(PhilipsRdeConfig config) async {
    final json = jsonEncode(config.toJson());
    await _storage.write(key: _kConfigKey, value: json);
    if (config.authToken != null && config.authToken!.isNotEmpty) {
      await _storage.write(key: _kAuthKey, value: config.authToken);
    } else {
      await _storage.delete(key: _kAuthKey);
    }
  }

  /// Wipes all Philips RDE configuration and consent from secure storage.
  Future<void> clear() async {
    await _storage.delete(key: _kConfigKey);
    await _storage.delete(key: _kAuthKey);
  }

  /// Returns true if consent has been granted (local file import is enabled).
  Future<bool> isConfigured() async {
    final config = await load();
    return config.consentGiven;
  }

  /// Returns true if a network endpoint is configured and consented.
  Future<bool> isNetworkConfigured() async {
    final config = await load();
    return config.isNetworkEnabled;
  }
}
