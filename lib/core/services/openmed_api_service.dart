import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../models/health_status.dart';
import '../../shared/models/biomarker_result.dart';
import 'biomarker_synonym_engine.dart';

// ── Public data types ──────────────────────────────────────────────────────────

class OpenMedApiResponse {
  final String requestId;
  final String? labProviderDetected;
  final List<BiomarkerResult> biomarkers;
  final List<OpenMedSection> sections;
  final OpenMedSummary summary;
  final String? pkLabNotes;
  final String disclaimer;
  final int processingMs;

  const OpenMedApiResponse({
    required this.requestId,
    this.labProviderDetected,
    required this.biomarkers,
    required this.sections,
    required this.summary,
    this.pkLabNotes,
    required this.disclaimer,
    required this.processingMs,
  });
}

class OpenMedSection {
  final String name;
  final String? headline;
  final int biomarkerCount;
  final int abnormalCount;

  const OpenMedSection({
    required this.name,
    this.headline,
    required this.biomarkerCount,
    required this.abnormalCount,
  });
}

class OpenMedSummary {
  final int total;
  final int normal;
  final int borderline;
  final int abnormal;
  final int critical;

  const OpenMedSummary({
    required this.total,
    required this.normal,
    required this.borderline,
    required this.abnormal,
    required this.critical,
  });
}

// ── Key management ─────────────────────────────────────────────────────────────

class _KeyStore {
  static const _storage = FlutterSecureStorage();
  static const _apiKeyKey = 'openmed_pk_api_key';
  static const _consentKey = 'openmed_pk_consent_given';

  static Future<String?> getApiKey() => _storage.read(key: _apiKeyKey);
  static Future<void> saveApiKey(String key) =>
      _storage.write(key: _apiKeyKey, value: key);

  static Future<bool> hasConsent() async {
    final val = await _storage.read(key: _consentKey);
    return val == 'true';
  }

  static Future<void> setConsent(bool value) =>
      _storage.write(key: _consentKey, value: value ? 'true' : 'false');

  static Future<void> revokeConsent() async {
    await _storage.delete(key: _consentKey);
    await _storage.delete(key: _apiKeyKey);
  }
}

// ── Request model ──────────────────────────────────────────────────────────────

class OpenMedAnalyzeRequest {
  final String ocrText;
  final String? labProviderHint;
  final int? ageYears;
  final String? biologicalSex; // 'male' | 'female'
  final bool includeUrdu;
  final bool includeConfidence;

  const OpenMedAnalyzeRequest({
    required this.ocrText,
    this.labProviderHint,
    this.ageYears,
    this.biologicalSex,
    this.includeUrdu = false,
    this.includeConfidence = true,
  });

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'ocr_text': ocrText,
      'options': {
        'include_urdu': includeUrdu,
        'include_reference_ranges': true,
        'include_confidence': includeConfidence,
      },
    };
    if (labProviderHint != null) map['lab_provider_hint'] = labProviderHint;
    if (ageYears != null || biologicalSex != null) {
      final ctx = <String, dynamic>{};
      if (ageYears != null) ctx['age_years'] = ageYears;
      if (biologicalSex != null) ctx['biological_sex'] = biologicalSex;
      map['patient_context'] = ctx;
    }
    return map;
  }
}

// ── PHI Stripper — removes any identifiable information before the call ────────

class _PhiStripper {
  static final _namePatterns = [
    // "Patient: ..." / "Patient Name: ..."
    RegExp(r'patient\s*(name)?\s*:\s*[^\n]+', caseSensitive: false),
    // "Name: ..."
    RegExp(r'\bname\s*:\s*[^\n]+', caseSensitive: false),
    // "CNIC / NIC / ID: ..."
    RegExp(r'(cnic|nic|national\s*id|id\s*no)\s*[:\-]?\s*[\d\-]+',
        caseSensitive: false),
    // "DOB / Date of Birth: ..."
    RegExp(r'(dob|date\s*of\s*birth)\s*[:\-]?\s*[^\n]+',
        caseSensitive: false),
    // "MRN / Medical Record: ..."
    RegExp(r'(mrn|medical\s*record\s*(no|number)?)\s*[:\-]?\s*[^\n]+',
        caseSensitive: false),
    // "Dr. FirstName LastName" / "Referred by: ..."
    RegExp(r'(refer+ed\s*by|physician|consultant)\s*[:\-]?\s*[^\n]+',
        caseSensitive: false),
    // Phone numbers
    RegExp(r'\b(\+?\d[\d\s\-]{7,14})\b'),
    // Email addresses
    RegExp(r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b'),
  ];

  static String strip(String text) {
    var result = text;
    for (final pattern in _namePatterns) {
      result = result.replaceAll(pattern, '');
    }
    return result;
  }
}

// ── Lab provider detector ──────────────────────────────────────────────────────

class _LabProviderDetector {
  static const _providers = {
    'chughtai': [
      'chughtai', 'chughtai lab', 'chughtai laboratory',
    ],
    'akuh': [
      'aga khan', 'aku', 'akuh', 'aku-issued',
    ],
    'shaukat_khanum': [
      'shaukat khanum', 'skmch', 'skm', 'shaukat cancer',
    ],
    'dr_essa': [
      'dr essa', 'essa laboratory', 'del', 'essa lab',
    ],
    'idc': [
      'idc', 'islamabad diagnostic', 'islamabad diagnostic centre',
    ],
    'excel_labs': [
      'excel labs', 'excel laboratory',
    ],
    'healthlabs': [
      'healthlabs', 'health labs pakistan', 'healthlabs.pk',
    ],
    'pims': [
      'pims', 'federal government', 'national hospital',
    ],
    'indus': [
      'indus hospital', 'indus health network',
    ],
    'lnh': [
      'liaquat national', 'lnh', 'liaquat national hospital',
    ],
    // US providers
    'quest': [
      'quest diagnostics', 'quest', 'quest lab',
    ],
    'labcorp': [
      'labcorp', 'laboratory corporation', 'lab corporation',
    ],
    'mayo': [
      'mayo clinic', 'mayo medical', 'mayo laboratory',
    ],
    'arup': [
      'arup laboratories', 'arup lab',
    ],
  };

  /// Detects the lab provider slug from report header lines.
  static String? detect(String ocrText) {
    final lower = ocrText.toLowerCase();
    for (final entry in _providers.entries) {
      for (final keyword in entry.value) {
        if (lower.contains(keyword)) return entry.key;
      }
    }
    return null;
  }
}

// ── Main service ───────────────────────────────────────────────────────────────

class OpenMedApiService {
  static const _baseUrl = 'https://openmed-pk.paysyslabs.com/api/v1';
  static const _timeout = Duration(seconds: 30);

  final BiomarkerSynonymEngine _synonymEngine;
  final http.Client _client;

  OpenMedApiService({
    BiomarkerSynonymEngine? synonymEngine,
    http.Client? client,
  })  : _synonymEngine = synonymEngine ?? BiomarkerSynonymEngine(),
        _client = client ?? http.Client();

  // ── Consent management ─────────────────────────────────────────────────────

  Future<bool> hasUserConsent() => _KeyStore.hasConsent();

  Future<void> grantConsent({required String apiKey}) async {
    await _KeyStore.saveApiKey(apiKey);
    await _KeyStore.setConsent(true);
  }

  Future<void> revokeConsent() => _KeyStore.revokeConsent();

  // ── Main analyze call ──────────────────────────────────────────────────────

  /// Analyzes a blood test report via the OpenMed PK API.
  ///
  /// - [rawOcrText]: full OCR output from ML Kit (may contain PHI — stripped here)
  /// - [ageYears] / [biologicalSex]: optional demographic context (anonymous)
  ///
  /// Returns null if: no consent, no API key, or network failure.
  Future<OpenMedApiResponse?> analyze({
    required String rawOcrText,
    int? ageYears,
    String? biologicalSex,
    bool includeUrdu = false,
  }) async {
    // Consent gate — never proceed without explicit opt-in
    if (!await hasUserConsent()) return null;

    final apiKey = await _KeyStore.getApiKey();
    if (apiKey == null || apiKey.isEmpty) return null;

    // Strip PHI before it leaves the device
    final cleanText = _PhiStripper.strip(rawOcrText);

    // Auto-detect lab provider from OCR text
    final providerHint = _LabProviderDetector.detect(cleanText);

    final request = OpenMedAnalyzeRequest(
      ocrText: cleanText,
      labProviderHint: providerHint,
      ageYears: ageYears,
      biologicalSex: biologicalSex,
      includeUrdu: includeUrdu,
    );

    try {
      final httpResponse = await _client
          .post(
            Uri.parse('$_baseUrl/analyze'),
            headers: {
              'Content-Type': 'application/json',
              'X-OpenMed-Key': apiKey,
              'Accept': 'application/json',
            },
            body: jsonEncode(request.toJson()),
          )
          .timeout(_timeout);

      if (httpResponse.statusCode == 200) {
        final body = jsonDecode(httpResponse.body) as Map<String, dynamic>;
        return _parseResponse(body);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ── Response parsing ───────────────────────────────────────────────────────

  OpenMedApiResponse _parseResponse(Map<String, dynamic> body) {
    final rawBiomarkers = (body['biomarkers'] as List<dynamic>? ?? []);
    final biomarkers = rawBiomarkers
        .cast<Map<String, dynamic>>()
        .map(_parseBiomarker)
        .whereType<BiomarkerResult>()
        .toList();

    final rawSections = (body['sections'] as List<dynamic>? ?? []);
    final sections = rawSections
        .cast<Map<String, dynamic>>()
        .map((s) => OpenMedSection(
              name: s['name'] as String? ?? 'Other',
              headline: s['headline'] as String?,
              biomarkerCount: (s['biomarker_count'] as num?)?.toInt() ?? 0,
              abnormalCount: (s['abnormal_count'] as num?)?.toInt() ?? 0,
            ))
        .toList();

    final rawSummary = body['summary'] as Map<String, dynamic>? ?? {};
    final summary = OpenMedSummary(
      total: (rawSummary['total_biomarkers'] as num?)?.toInt() ?? 0,
      normal: (rawSummary['normal'] as num?)?.toInt() ?? 0,
      borderline: (rawSummary['borderline'] as num?)?.toInt() ?? 0,
      abnormal: (rawSummary['abnormal'] as num?)?.toInt() ?? 0,
      critical: (rawSummary['critical'] as num?)?.toInt() ?? 0,
    );

    return OpenMedApiResponse(
      requestId: body['request_id'] as String? ?? '',
      labProviderDetected: body['lab_provider_detected'] as String?,
      biomarkers: biomarkers,
      sections: sections,
      summary: summary,
      pkLabNotes: body['pk_lab_notes'] as String?,
      disclaimer: body['disclaimer'] as String? ??
          'Not a diagnostic tool. Review all results with a qualified clinician.',
      processingMs: (body['processing_ms'] as num?)?.toInt() ?? 0,
    );
  }

  BiomarkerResult? _parseBiomarker(Map<String, dynamic> raw) {
    try {
      final label = raw['label'] as String? ?? '';
      final value = (raw['value'] as num?)?.toDouble();
      final unit = raw['unit'] as String? ?? '';
      if (value == null) return null;

      // Use API's canonical name if valid; otherwise resolve locally
      final apiCanonical = raw['canonical_name'] as String?;
      final canonical = (apiCanonical != null && apiCanonical.isNotEmpty)
          ? apiCanonical
          : (_synonymEngine.resolveCanonicalName(label) ?? label.toLowerCase());

      final statusStr = raw['status'] as String? ?? 'normal';
      final status = _parseStatus(statusStr);

      // Use API interpretation as the interpretation field
      final interpretationEn = raw['interpretation_en'] as String?;

      return BiomarkerResult(
        label: label,
        canonicalName: canonical,
        value: value,
        unit: unit,
        status: status,
        referenceRange: raw['reference_range'] as String?,
        flag: raw['flag'] as String?,
        interpretation: interpretationEn,
        panel: raw['panel'] as String?,
      );
    } catch (_) {
      return null;
    }
  }

  HealthStatus _parseStatus(String s) {
    switch (s.toLowerCase()) {
      case 'low':
        return HealthStatus.low;
      case 'high':
        return HealthStatus.high;
      case 'critical_low':
        return HealthStatus.low;
      case 'critical_high':
        return HealthStatus.high;
      case 'borderline':
        return HealthStatus.caution;
      default:
        return HealthStatus.normal;
    }
  }
}
