import '../data/medical_glossary.dart';
import 'biomarker_synonym_engine.dart';

// ── Result type ───────────────────────────────────────────────────────────────

/// Result of attempting to correct and resolve an OCR-scanned label.
class WordCorrectionResult {
  /// The normalised / corrected label (e.g. "QRSD" for input "PRSD").
  final String correctedLabel;

  /// The canonical biomarker name, if resolved (e.g. 'alt', 'tsh').
  final String? canonicalName;

  /// Human-readable reference range from the medical glossary, if the
  /// canonical was found there but not in [HealthStatusEngine].
  /// Empty string when no glossary fallback is available.
  final String glossaryRange;

  /// Whether the label was automatically corrected from the raw OCR text.
  final bool wasAutoCorrected;

  /// Confidence: 1.0 = exact match, 0.8 = strip-parenthetical, 0.6 = contains,
  /// 0.4 = fuzzy (edit distance ≤ 2), 0.0 = unresolved.
  final double confidence;

  const WordCorrectionResult({
    required this.correctedLabel,
    this.canonicalName,
    this.glossaryRange = '',
    this.wasAutoCorrected = false,
    this.confidence = 0.0,
  });
}

// ── Service ───────────────────────────────────────────────────────────────────

/// Bridges raw OCR label text with the medical glossary and synonym engine.
///
/// ### Processing order
/// 1. **OCR normalisation** — collapse extra spaces inside abbreviations,
///    normalise dot-notation, strip scanner artefact characters.
/// 2. **Synonym engine** — exact, strip-parenthetical, and contains passes.
/// 3. **Fuzzy match** — Levenshtein distance ≤ 2 against every known synonym
///    (only for short labels ≤ 20 chars, to avoid false positives).
/// 4. **Glossary fallback range** — if the canonical was found, look up the
///    [GlossaryEntry.normalRange] from [kMedicalGlossary] and surface it when
///    [HealthStatusEngine.getReferenceRangeText] returns an empty string.
///
/// This service is **pure Dart** — no LLM, no network, deterministic.
class WordSensitivityService {
  final BiomarkerSynonymEngine _synonymEngine;

  // Pre-built: canonical → glossary normalRange (populated in constructor)
  late final Map<String, String> _glossaryRanges;

  // All known synonyms flattened for fuzzy matching:
  // entry = (synonym_lowercase, canonical)
  late final List<(String, String)> _flatSynonyms;

  WordSensitivityService({BiomarkerSynonymEngine? synonymEngine})
      : _synonymEngine = synonymEngine ?? BiomarkerSynonymEngine() {
    _buildGlossaryRanges();
    _buildFlatSynonyms();
  }

  // ── Public API ───────────────────────────────────────────────────────────────

  /// Attempts to correct [rawLabel] and resolve it to a canonical biomarker
  /// name, returning a [WordCorrectionResult] with everything the caller needs.
  WordCorrectionResult resolve(String rawLabel) {
    final normalised = _normaliseOcrLabel(rawLabel);
    final wasChanged = normalised.toLowerCase() != rawLabel.trim().toLowerCase();

    // Pass 1-3: synonym engine (exact → strip-paren → contains)
    final canonical = _synonymEngine.resolveCanonicalName(normalised);
    if (canonical != null) {
      return WordCorrectionResult(
        correctedLabel: normalised,
        canonicalName: canonical,
        glossaryRange: _glossaryRanges[canonical] ?? '',
        wasAutoCorrected: wasChanged,
        confidence: _confidenceForSynonymPass(normalised, canonical),
      );
    }

    // Pass 4: fuzzy (only if label is short enough to be an abbreviation)
    if (normalised.length <= 25) {
      final fuzzyCanonical = _fuzzyMatch(normalised);
      if (fuzzyCanonical != null) {
        return WordCorrectionResult(
          correctedLabel: normalised,
          canonicalName: fuzzyCanonical,
          glossaryRange: _glossaryRanges[fuzzyCanonical] ?? '',
          wasAutoCorrected: true,
          confidence: 0.4,
        );
      }
    }

    // Unresolved — return normalised label with no canonical
    return WordCorrectionResult(
      correctedLabel: normalised,
      wasAutoCorrected: wasChanged,
      confidence: 0.0,
    );
  }

  /// Returns the medical-glossary reference range for [canonicalName], or ''
  /// if the glossary has no entry for it. Used as fallback when
  /// [HealthStatusEngine.getReferenceRangeText] returns an empty string.
  String getGlossaryRange(String canonicalName) =>
      _glossaryRanges[canonicalName] ?? '';

  // ── OCR label normalisation ──────────────────────────────────────────────────

  /// Normalises common OCR artefacts in lab report labels.
  ///
  /// Examples:
  /// - "S G P T (A L T)"    → "SGPT (ALT)"
  /// - "SERUM.CHOLES TEROL" → "SERUM CHOLESTEROL"
  /// - "V L D L - C H O L" → "VLDL-CHOL"
  /// - "S.G.O.T."           → "SGOT"
  /// - "SERUM ALK.PHOSPHATASE" → unchanged (dot in label is intentional)
  String _normaliseOcrLabel(String raw) {
    var t = raw.trim();

    // 1. Collapse spaces inserted between letters of a short abbreviation
    //    e.g. "S G P T" (≤6 single-letter tokens) → "SGPT"
    t = t.replaceAllMapped(
      RegExp(r'\b([A-Z])\s([A-Z])\s([A-Z])\s?([A-Z])?\s?([A-Z])?\b'),
      (m) {
        final parts = [m.group(1), m.group(2), m.group(3), m.group(4), m.group(5)]
            .whereType<String>()
            .join();
        // Only collapse if all groups are single uppercase letters
        return parts;
      },
    );

    // 2. Collapse OCR-split mid-word spaces in common long labels
    //    e.g. "CHOLES TEROL" → "CHOLESTEROL"
    const splitFixes = <String, String>{
      'CHOLES TEROL': 'CHOLESTEROL',
      'CHOLESTROL':   'CHOLESTEROL',   // AKUH typo — missing E
      'BILIRUBN':     'BILIRUBIN',
      'PHOSPHATASE':  'PHOSPHATASE',   // no-op, sanity keep
      'TRIGLYCERIDE': 'TRIGLYCERIDES', // normalise singular → plural
      'C-REACTIVE':   'C-REACTIVE',    // already correct, no-op
    };
    for (final entry in splitFixes.entries) {
      t = t.replaceAll(entry.key, entry.value);
    }

    // 3. Remove inter-character dots in abbreviations: "S.G.P.T." → "SGPT"
    //    Only when the string is ALL dot-separated single chars, not "Serum.Cholesterol"
    if (RegExp(r'^([A-Za-z]\.){2,}$').hasMatch(t) ||
        RegExp(r'^([A-Za-z]\.[A-Za-z]\.)+[A-Za-z]?\.?$').hasMatch(t)) {
      t = t.replaceAll('.', '');
    }

    // 4. Normalise multi-space → single space
    t = t.replaceAll(RegExp(r'  +'), ' ').trim();

    return t;
  }

  // ── Synonym engine confidence estimate ──────────────────────────────────────

  double _confidenceForSynonymPass(String normalised, String canonical) {
    final lower = normalised.toLowerCase();
    for (final syn in _synonymEngine.listSynonyms(canonical)) {
      if (syn.toLowerCase() == lower) return 1.0;
    }
    final stripped = normalised
        .replaceAll(RegExp(r'\s*\([^)]*\)'), '')
        .trim()
        .toLowerCase();
    for (final syn in _synonymEngine.listSynonyms(canonical)) {
      if (syn.toLowerCase() == stripped) return 0.8;
    }
    return 0.6; // contains match
  }

  // ── Levenshtein fuzzy matching ────────────────────────────────────────────────

  /// Returns the canonical name for the closest synonym within edit distance 2,
  /// or null if nothing is close enough.
  String? _fuzzyMatch(String label) {
    final target = label.toLowerCase();
    String? bestCanonical;
    int bestDist = 3; // threshold: only accept ≤ 2

    for (final (syn, canonical) in _flatSynonyms) {
      // Fast length pre-filter
      if ((syn.length - target.length).abs() > 3) continue;
      final dist = _levenshtein(target, syn);
      if (dist < bestDist) {
        bestDist = dist;
        bestCanonical = canonical;
      }
    }
    return bestCanonical;
  }

  /// Classic iterative Levenshtein distance.
  static int _levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;

    final dp = List<int>.generate(b.length + 1, (i) => i);
    for (int i = 1; i <= a.length; i++) {
      int prev = dp[0];
      dp[0] = i;
      for (int j = 1; j <= b.length; j++) {
        final temp = dp[j];
        dp[j] = a[i - 1] == b[j - 1]
            ? prev
            : 1 + [prev, dp[j], dp[j - 1]].reduce((a, b) => a < b ? a : b);
        prev = temp;
      }
    }
    return dp[b.length];
  }

  // ── Initialisation helpers ────────────────────────────────────────────────────

  void _buildGlossaryRanges() {
    _glossaryRanges = {};
    for (final entry in kMedicalGlossary) {
      if (entry.normalRange == null || entry.normalRange!.isEmpty) continue;
      // Try to find the canonical name for this glossary term
      final canonical = _synonymEngine.resolveCanonicalName(entry.term)
          ?? _synonymEngine.resolveCanonicalName(entry.aliases.isNotEmpty
              ? entry.aliases.first
              : entry.term);
      if (canonical != null) {
        _glossaryRanges[canonical] = entry.normalRange!;
      }
    }
  }

  void _buildFlatSynonyms() {
    _flatSynonyms = [];
    for (final canonical in _synonymEngine.getAllCanonicalNames()) {
      for (final syn in _synonymEngine.listSynonyms(canonical)) {
        _flatSynonyms.add((syn.toLowerCase(), canonical));
      }
    }
  }
}
