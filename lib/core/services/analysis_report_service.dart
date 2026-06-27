import 'package:myhealthnumbers/shared/models/biomarker_result.dart';
import 'package:myhealthnumbers/core/models/health_status.dart';

class ReportSection {
  final String title;
  final List<BiomarkerResult> biomarkers;
  final String? headline;

  const ReportSection({
    required this.title,
    required this.biomarkers,
    this.headline,
  });
}

class ReportAnalysis {
  final int totalFound;
  final int normalCount;
  final int cautionCount;
  final int highCount;
  final int lowCount;
  final int needsReviewCount;
  final List<ReportSection> sections;
  final String plainTextSummary;

  const ReportAnalysis({
    required this.totalFound,
    required this.normalCount,
    required this.cautionCount,
    required this.highCount,
    required this.lowCount,
    required this.needsReviewCount,
    required this.sections,
    required this.plainTextSummary,
  });
}

class AnalysisReportService {

  // ── Canonical-name → section fallback (used when panel field is null) ──────
  // Primary grouping: result.panel (RCPA header detected by parser).
  // Fallback: this map keyed by canonical name.
  static const _canonicalSectionMap = <String, String>{
    // ── Metabolic / Diabetes ───────────────────────────────────────────────
    'fasting_glucose':        'Metabolic / Diabetes',
    'hba1c':                  'Metabolic / Diabetes',
    'fasting_insulin':        'Metabolic / Diabetes',
    'homa_ir':                'Metabolic / Diabetes',
    // ── Lipid Panel ───────────────────────────────────────────────────────
    'total_cholesterol':      'Lipid Panel',
    'ldl':                    'Lipid Panel',
    'hdl':                    'Lipid Panel',
    'triglycerides':          'Lipid Panel',
    'vldl':                   'Lipid Panel',
    'non_hdl':                'Lipid Panel',
    'apob':                   'Lipid Panel',
    'lp_a':                   'Lipid Panel',
    'tg_hdl_ratio':           'Lipid Panel',
    // ── Liver Function ────────────────────────────────────────────────────
    'alt':                    'Liver Function',
    'ast':                    'Liver Function',
    'ggt':                    'Liver Function',
    'alp':                    'Liver Function',
    'bilirubin':              'Liver Function',
    'albumin':                'Liver Function',
    'total_protein':          'Liver Function',
    'globulin':               'Liver Function',
    // ── Kidney Function ───────────────────────────────────────────────────
    'creatinine':             'Kidney Function',
    'egfr':                   'Kidney Function',
    'urea':                   'Kidney Function',
    'uric_acid':              'Kidney Function',
    'cystatin_c':             'Kidney Function',
    'sodium':                 'Kidney Function',
    'potassium':              'Kidney Function',
    'chloride':               'Kidney Function',
    'bicarbonate':            'Kidney Function',
    // ── Electrolytes (standalone panel) ──────────────────────────────────
    'magnesium':              'Electrolytes',
    'calcium':                'Electrolytes',
    'phosphate':              'Electrolytes',
    // ── Thyroid ───────────────────────────────────────────────────────────
    'tsh':                    'Thyroid',
    'free_t4':                'Thyroid',
    'free_t3':                'Thyroid',
    'anti_tpo':               'Thyroid',
    'anti_thyroglobulin':     'Thyroid',
    // ── Full Blood Count ──────────────────────────────────────────────────
    'haemoglobin':            'Full Blood Count',
    'haematocrit':            'Full Blood Count',
    'rbc':                    'Full Blood Count',
    'wbc':                    'Full Blood Count',
    'platelets':              'Full Blood Count',
    'mcv':                    'Full Blood Count',
    'mch':                    'Full Blood Count',
    'mchc':                   'Full Blood Count',
    'rdw':                    'Full Blood Count',
    'neutrophils':            'Full Blood Count',
    'lymphocytes':            'Full Blood Count',
    'monocytes':              'Full Blood Count',
    'eosinophils':            'Full Blood Count',
    'basophils':              'Full Blood Count',
    'mpv':                    'Full Blood Count',
    'esr':                    'Full Blood Count',
    // ── Iron Studies ──────────────────────────────────────────────────────
    'ferritin':               'Iron Studies',
    'iron':                   'Iron Studies',
    'tibc':                   'Iron Studies',
    'transferrin_saturation': 'Iron Studies',
    // ── Vitamins & Minerals ───────────────────────────────────────────────
    'vitamin_d':              'Vitamins & Minerals',
    'vitamin_b12':            'Vitamins & Minerals',
    'folate':                 'Vitamins & Minerals',
    'zinc':                   'Vitamins & Minerals',
    // ── Inflammation ──────────────────────────────────────────────────────
    'hs_crp':                 'Inflammation',
    'crp':                    'Inflammation',
    'fibrinogen':             'Inflammation',
    // ── Hormones ──────────────────────────────────────────────────────────
    'testosterone':           'Hormones',
    'free_testosterone':      'Hormones',
    'shbg':                   'Hormones',
    'cortisol':               'Hormones',
    'igf1':                   'Hormones',
    'psa':                    'Hormones',
    'estradiol':              'Hormones',
    'progesterone':           'Hormones',
    'lh':                     'Hormones',
    'fsh':                    'Hormones',
    'prolactin':              'Hormones',
    'amh':                    'Hormones',
    'dhea_s':                 'Hormones',
    // ── Bone Chemistry ────────────────────────────────────────────────────
    'bone_density':           'Bone Chemistry',
    // ── Cardiac ───────────────────────────────────────────────────────────
    'troponin':               'Cardiac',
    'bnp':                    'Cardiac',
    'nt_probnp':              'Cardiac',
  };

  // Display order for sections
  static const _sectionOrder = [
    'Metabolic / Diabetes',
    'Lipid Panel',
    'Liver Function',
    'Kidney Function',
    'Electrolytes',
    'Full Blood Count',
    'Iron Studies',
    'Thyroid',
    'Vitamins & Minerals',
    'Inflammation',
    'Hormones',
    'Bone Chemistry',
    'Cardiac',
    'Coagulation',
    'Other',
  ];

  ReportAnalysis generateReport(List<BiomarkerResult> results) {
    if (results.isEmpty) {
      return const ReportAnalysis(
        totalFound: 0,
        normalCount: 0,
        cautionCount: 0,
        highCount: 0,
        lowCount: 0,
        needsReviewCount: 0,
        sections: [],
        plainTextSummary: 'No biomarkers detected.',
      );
    }

    // Count by status
    int normal = 0, caution = 0, high = 0, low = 0, needsReview = 0;
    for (final r in results) {
      switch (r.status) {
        case HealthStatus.normal:      normal++;      break;
        case HealthStatus.caution:     caution++;     break;
        case HealthStatus.high:        high++;        break;
        case HealthStatus.low:         low++;         break;
        case HealthStatus.needsReview: needsReview++; break;
      }
    }

    // Group by section:
    //   Priority 1 — result.panel (detected from RCPA section header in OCR)
    //   Priority 2 — _canonicalSectionMap lookup by canonical name
    //   Priority 3 — 'Other'
    final grouped = <String, List<BiomarkerResult>>{};
    for (final r in results) {
      String section;
      if (r.panel != null && r.panel!.isNotEmpty) {
        // Normalize panel name to match our section order list
        section = _normalizePanelName(r.panel!);
      } else {
        section = _canonicalSectionMap[r.canonicalName] ?? 'Other';
      }
      grouped.putIfAbsent(section, () => []).add(r);
    }

    // Build sections in defined order, then append any unrecognized ones
    final sections = <ReportSection>[];
    final handledSections = <String>{};
    for (final sectionName in _sectionOrder) {
      final biomarkers = grouped[sectionName];
      if (biomarkers == null || biomarkers.isEmpty) continue;
      handledSections.add(sectionName);
      final headline = _generateHeadline(sectionName, biomarkers);
      sections.add(ReportSection(title: sectionName, biomarkers: biomarkers, headline: headline));
    }
    // Any novel panel names detected from headers that aren't in _sectionOrder
    for (final entry in grouped.entries) {
      if (!handledSections.contains(entry.key) && entry.value.isNotEmpty) {
        sections.add(ReportSection(title: entry.key, biomarkers: entry.value));
      }
    }

    final summary = _buildPlainText(results.length, normal, caution, high, low, sections);

    return ReportAnalysis(
      totalFound: results.length,
      normalCount: normal,
      cautionCount: caution,
      highCount: high,
      lowCount: low,
      needsReviewCount: needsReview,
      sections: sections,
      plainTextSummary: summary,
    );
  }

  /// Normalizes panel names from the parser to match our section order list.
  String _normalizePanelName(String panel) {
    // Already in our list? Return as-is.
    if (_sectionOrder.contains(panel)) return panel;
    // Map variants
    const variants = <String, String>{
      'metabolic / diabetes': 'Metabolic / Diabetes',
      'metabolic/diabetes':   'Metabolic / Diabetes',
      'metabolic':            'Metabolic / Diabetes',
      'kidney function':      'Kidney Function',
      'renal function':       'Kidney Function',
      'liver function':       'Liver Function',
      'full blood count':     'Full Blood Count',
      'blood count':          'Full Blood Count',
      'fbc':                  'Full Blood Count',
      'iron studies':         'Iron Studies',
      'haematinics':          'Iron Studies',
      'vitamins':             'Vitamins & Minerals',
      'vitamins & minerals':  'Vitamins & Minerals',
      'electrolytes':         'Electrolytes',
      'inflammation':         'Inflammation',
      'inflammatory':         'Inflammation',
      'hormones':             'Hormones',
      'thyroid':              'Thyroid',
      'lipid panel':          'Lipid Panel',
      'lipids':               'Lipid Panel',
      'cardiac':              'Cardiac',
      'bone chemistry':       'Bone Chemistry',
      'coagulation':          'Coagulation',
    };
    return variants[panel.toLowerCase()] ?? panel;
  }

  // ── Clinical headlines ─────────────────────────────────────────────────────
  String? _generateHeadline(String section, List<BiomarkerResult> biomarkers) {
    final byCanonical = {for (final b in biomarkers) b.canonicalName: b};

    switch (section) {
      case 'Metabolic / Diabetes':
        final hba1c = byCanonical['hba1c'];
        final glucose = byCanonical['fasting_glucose'];
        final homaIr = byCanonical['homa_ir'];
        final insulin = byCanonical['fasting_insulin'];
        if (homaIr?.status == HealthStatus.high) return 'Elevated HOMA-IR — possible insulin resistance';
        if (hba1c?.status == HealthStatus.high) return 'HbA1c elevated — possible pre-diabetes or diabetes';
        if (hba1c?.status == HealthStatus.caution) return 'HbA1c borderline — pre-diabetic range';
        if (glucose?.status == HealthStatus.high) return 'Fasting glucose elevated';
        if (insulin?.status == HealthStatus.high) return 'Fasting insulin elevated — check insulin resistance';
        return null;

      case 'Lipid Panel':
        final ldl = byCanonical['ldl'];
        final hdl = byCanonical['hdl'];
        final tg = byCanonical['triglycerides'];
        final tc = byCanonical['total_cholesterol'];
        final apob = byCanonical['apob'];
        if (ldl?.status == HealthStatus.high && hdl?.status == HealthStatus.low) {
          return 'Elevated LDL with low HDL — significant cardiovascular risk';
        }
        if (apob?.status == HealthStatus.high) return 'ApoB elevated — atherogenic particle burden high';
        if (ldl?.status == HealthStatus.high) return 'LDL cholesterol elevated — cardiovascular risk factor';
        if (tg?.status == HealthStatus.high && hdl?.status == HealthStatus.low) return 'High TG + low HDL — metabolic syndrome pattern';
        if (tg?.status == HealthStatus.high) return 'Triglycerides elevated — metabolic risk factor';
        if (tc?.status == HealthStatus.high) return 'Total cholesterol elevated';
        if (hdl?.status == HealthStatus.low) return 'HDL low — reduced cardiovascular protection';
        return null;

      case 'Liver Function':
        final alt = byCanonical['alt'];
        final ast = byCanonical['ast'];
        final ggt = byCanonical['ggt'];
        final alb = byCanonical['albumin'];
        if (alt?.status == HealthStatus.high && ast?.status == HealthStatus.high && ggt?.status == HealthStatus.high) {
          return 'ALT, AST and GGT all elevated — significant hepatic stress';
        }
        if (alt?.status == HealthStatus.high || ast?.status == HealthStatus.high) {
          return 'Transaminases elevated — hepatocellular injury possible';
        }
        if (ggt?.status == HealthStatus.high) return 'GGT elevated — liver/biliary involvement or alcohol';
        if (alb?.status == HealthStatus.low) return 'Albumin low — hepatic synthetic function may be reduced';
        return null;

      case 'Kidney Function':
        final egfr = byCanonical['egfr'];
        final creatinine = byCanonical['creatinine'];
        final sodium = byCanonical['sodium'];
        final potassium = byCanonical['potassium'];
        if (egfr?.status == HealthStatus.low && creatinine?.status == HealthStatus.high) {
          return 'eGFR reduced + creatinine elevated — impaired renal function';
        }
        if (egfr?.status == HealthStatus.low) return 'eGFR reduced — renal function may be impaired';
        if (creatinine?.status == HealthStatus.high) return 'Creatinine elevated — kidney function check recommended';
        if (potassium?.status == HealthStatus.high) return 'Hyperkalaemia — monitor cardiac risk';
        if (potassium?.status == HealthStatus.low) return 'Hypokalaemia — electrolyte imbalance';
        if (sodium?.status != HealthStatus.normal && sodium != null) return 'Sodium abnormal — fluid/electrolyte imbalance';
        return null;

      case 'Full Blood Count':
        final hb = byCanonical['haemoglobin'];
        final mcv = byCanonical['mcv'];
        final mch = byCanonical['mch'];
        final wbc = byCanonical['wbc'];
        final platelets = byCanonical['platelets'];
        if (hb?.status == HealthStatus.low && mcv?.status == HealthStatus.low && mch?.status == HealthStatus.low) {
          return 'Microcytic hypochromic anaemia — likely iron deficiency';
        }
        if (hb?.status == HealthStatus.low) return 'Haemoglobin low — anaemia present';
        if (wbc?.status == HealthStatus.high) return 'WBC elevated — infection or inflammatory response';
        if (wbc?.status == HealthStatus.low) return 'WBC low — immune suppression possible';
        if (platelets?.status == HealthStatus.low) return 'Platelets low — thrombocytopaenia';
        return null;

      case 'Iron Studies':
        final ferritin = byCanonical['ferritin'];
        final iron = byCanonical['iron'];
        final tsat = byCanonical['transferrin_saturation'];
        final b12 = byCanonical['vitamin_b12'];
        final folate = byCanonical['folate'];
        if (ferritin?.status == HealthStatus.low && iron?.status == HealthStatus.low) {
          return 'Ferritin and serum iron low — iron deficiency confirmed';
        }
        if (ferritin?.status == HealthStatus.low) return 'Ferritin low — iron stores depleted';
        if (ferritin?.status == HealthStatus.high) return 'Ferritin elevated — iron overload or acute phase response';
        if (tsat?.status == HealthStatus.low) return 'Transferrin saturation low — functional iron deficiency';
        if (b12?.status == HealthStatus.low) return 'Vitamin B12 low — cobalamin deficiency';
        if (folate?.status == HealthStatus.low) return 'Folate low — may cause macrocytic anaemia';
        return null;

      case 'Thyroid':
        final tsh = byCanonical['tsh'];
        final ft4 = byCanonical['free_t4'];
        final ft3 = byCanonical['free_t3'];
        if (tsh?.status == HealthStatus.high && ft4?.status == HealthStatus.low) return 'Primary hypothyroidism pattern — high TSH + low Free T4';
        if (tsh?.status == HealthStatus.low && ft4?.status == HealthStatus.high) return 'Hyperthyroidism pattern — suppressed TSH + high Free T4';
        if (tsh?.status == HealthStatus.high) return 'TSH elevated — possible subclinical or overt hypothyroidism';
        if (tsh?.status == HealthStatus.low) return 'TSH suppressed — possible hyperthyroidism';
        if (ft3?.status == HealthStatus.low && ft4?.status == HealthStatus.normal) return 'Low T3 syndrome — consider non-thyroidal illness';
        return null;

      case 'Inflammation':
        final crp = byCanonical['hs_crp'] ?? byCanonical['crp'];
        final esr = byCanonical['esr'];
        if (crp?.status == HealthStatus.high && esr?.status == HealthStatus.high) return 'CRP and ESR both elevated — active systemic inflammation';
        if (crp?.status == HealthStatus.high) return 'hsCRP elevated — systemic inflammation or cardiovascular risk';
        if (crp?.status == HealthStatus.caution) return 'hsCRP borderline — intermediate cardiovascular inflammatory risk';
        return null;

      case 'Vitamins & Minerals':
        final vitD = byCanonical['vitamin_d'];
        final b12 = byCanonical['vitamin_b12'];
        final folate = byCanonical['folate'];
        final zinc = byCanonical['zinc'];
        final concerns = <String>[];
        if (vitD?.status == HealthStatus.low) concerns.add('Vitamin D deficient');
        if (b12?.status == HealthStatus.low) concerns.add('B12 low');
        if (folate?.status == HealthStatus.low) concerns.add('Folate low');
        if (zinc?.status == HealthStatus.low) concerns.add('Zinc low');
        return concerns.isNotEmpty ? concerns.join(' · ') : null;

      case 'Hormones':
        final testo = byCanonical['testosterone'];
        final shbg = byCanonical['shbg'];
        final cortisol = byCanonical['cortisol'];
        final prolactin = byCanonical['prolactin'];
        final psa = byCanonical['psa'];
        if (testo?.status == HealthStatus.low && shbg?.status == HealthStatus.high) return 'Low testosterone + high SHBG — androgen availability reduced';
        if (testo?.status == HealthStatus.low) return 'Testosterone low — consider hypogonadism';
        if (cortisol?.status == HealthStatus.high) return 'Cortisol elevated — stress response or adrenal investigation warranted';
        if (prolactin?.status == HealthStatus.high) return 'Prolactin elevated — galactorrhoea or pituitary check';
        if (psa?.status == HealthStatus.high) return 'PSA elevated — urological review recommended';
        return null;

      default:
        final concerning = biomarkers.where((b) => b.status == HealthStatus.high || b.status == HealthStatus.low).toList();
        if (concerning.isNotEmpty) return '${concerning.map((b) => b.label).join(', ')} out of range';
        return null;
    }
  }

  // ── Plain-text report ──────────────────────────────────────────────────────
  String _statusIcon(HealthStatus s) {
    switch (s) {
      case HealthStatus.normal:      return '✅';
      case HealthStatus.caution:     return '⚠';
      case HealthStatus.high:        return '🔴';
      case HealthStatus.low:         return '🔵';
      case HealthStatus.needsReview: return '❓';
    }
  }

  String _buildPlainText(int total, int normal, int caution, int high, int low, List<ReportSection> sections) {
    final buf = StringBuffer();
    buf.writeln('═══════════════════════════════════════');
    buf.writeln('  MY HEALTH NUMBERS — REPORT ANALYSIS');
    buf.writeln('═══════════════════════════════════════');
    buf.writeln();
    buf.writeln('Found $total biomarkers:');
    buf.write('  ✅ $normal Normal');
    if (caution > 0) buf.write('  ⚠ $caution Borderline');
    if (high > 0)    buf.write('  🔴 $high High');
    if (low > 0)     buf.write('  🔵 $low Low');
    buf.writeln();
    buf.writeln();

    for (final section in sections) {
      buf.writeln('── ${section.title.toUpperCase()} ──');
      if (section.headline != null) {
        buf.writeln('  ⚑ ${section.headline}');
      }
      for (final b in section.biomarkers) {
        final icon = _statusIcon(b.status);
        final refStr = b.referenceRange != null ? ' (ref: ${b.referenceRange})' : '';
        final flagStr = b.flag != null ? ' [${b.flag}]' : '';
        buf.writeln('  $icon ${b.label}: ${b.value} ${b.unit}$flagStr$refStr');
        buf.writeln('     ${b.interpretation ?? ''}');
      }
      buf.writeln();
    }

    buf.writeln('───────────────────────────────────────');
    buf.writeln('⚕  For personal health tracking only.');
    buf.writeln('   Always discuss results with your');
    buf.writeln('   healthcare provider.');
    buf.writeln('───────────────────────────────────────');
    return buf.toString();
  }
}
