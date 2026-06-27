import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';
import 'package:go_router/go_router.dart';
import '../../presentation/theme.dart';
import 'ecg_measurement.dart';
import 'ecg_parser_service.dart';
import 'ecg_interpretation_engine.dart';
import 'ecg_report_service.dart';
import 'ecg_cardio_widgets.dart';
import 'ecg_spatial_parser.dart';
import 'ecg_waveform_analyzer.dart';
import 'ecg_image_trace_extractor.dart';
import 'philips/philips_rde_config.dart';
import 'philips/philips_rde_consent_screen.dart';
import 'philips/philips_scp_ecg_parser.dart';
import 'philips/openmed_philips_rde.dart';
// Note: OcrService is at lib/features/ocr/ocr_service.dart
// OcrManager is at lib/features/ocr/ocr_manager.dart
// GoogleMlKitOcrProvider is at lib/features/ocr/google_mlkit_ocr_provider.dart
// MockOcrProvider is at lib/features/ocr/mock_ocr_provider.dart
import '../ocr/google_mlkit_ocr_provider.dart';
import '../ocr/ocr_manager.dart';
import '../ocr/mock_ocr_provider.dart';
import '../ocr/ocr_service.dart';

enum _ScanState { idle, scanning, parsed, error }

enum _EcgViewMode { summary, cardiologist, findings }

class EcgScreen extends StatefulWidget {
  final String? initialOcrText;

  const EcgScreen({super.key, this.initialOcrText});

  @override
  State<EcgScreen> createState() => _EcgScreenState();
}

class _EcgScreenState extends State<EcgScreen> {
  _ScanState _scanState = _ScanState.idle;
  EcgInterpretationResult? _result;
  EcgDiagnosticResult? _auditResult;       // from EcgWaveformAnalyzer
  EcgImageFindings? _imageFindings;         // from EcgImageTraceExtractor
  String? _ecgSource;                       // 'ocr' | 'philips_scp'
  String? _rawOcrText;
  String? _errorMessage;
  bool _ocrExpanded = false;
  bool _auditExpanded = false;
  _EcgViewMode _viewMode = _EcgViewMode.summary;

  final ImagePicker _imagePicker = ImagePicker();

  late final OcrService _ocrService;

  @override
  void initState() {
    super.initState();
    final manager = OcrManager(
      primaryProvider: GoogleMlKitOcrProvider(),
      fallbackProvider: MockOcrProvider(
        mockText: '',
        mockConfidence: 0.80,
      ),
      cloudFallbackOptIn: false,
    );
    _ocrService = OcrService(manager);

    if (widget.initialOcrText != null && widget.initialOcrText!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _processOcrText(widget.initialOcrText!);
      });
    }
  }

  // ── Process OCR text through the ECG pipeline ──────────────────────────────

  Future<void> _processOcrText(
    String text, {
    List<dynamic>? textBlocks, // TextBlock list from ML Kit, if available
    String? imagePath,          // source image path for waveform analysis
  }) async {
    setState(() {
      _scanState = _ScanState.scanning;
      _rawOcrText = text;
      _errorMessage = null;
    });

    try {
      final parserService = EcgParserService();

      if (!parserService.looksLikeEcgReport(text)) {
        setState(() {
          _scanState = _ScanState.error;
          _errorMessage =
              'This doesn\'t appear to be an ECG report. '
              'Please scan the printed ECG machine report '
              '(not the waveform tracing image).';
        });
        return;
      }

      // ── Step 1: Text-based parse (rhythm phrases, interpretation text) ─────
      EcgMeasurements? textMeasurements = parserService.parseText(text);

      // ── Step 2: Spatial parse (bounding-box measurement table) ─────────────
      // If ML Kit blocks are available, the spatial parser is more accurate
      // for numeric interval values.  Merge: spatial wins on intervals,
      // text parser fills in rhythm phrases that spatial misses.
      EcgMeasurements? spatialMeasurements;
      if (textBlocks != null && textBlocks.isNotEmpty) {
        try {
          // TextBlock is from google_mlkit_text_recognition — cast is safe
          // because GoogleMlKitOcrProvider always provides this type.
          spatialMeasurements = EcgSpatialParser().toMeasurements(
            textBlocks.cast(),
          );
        } catch (_) {
          // Spatial parse failure is non-fatal — fall through to text result
        }
      }

      // ── Step 3: Merge measurements (spatial → interval precision; text → rhythm) ──
      final merged = _mergeMeasurements(spatialMeasurements, textMeasurements);

      if (merged == null || !merged.hasMeaningfulData) {
        setState(() {
          _scanState = _ScanState.error;
          _errorMessage =
              'Could not extract ECG measurements from this report. '
              'Ensure the scan captures the printed measurement table clearly.';
        });
        return;
      }

      // ── Step 4: Main interpretation (ACC/AHA rule engine) ─────────────────
      final interpretationResult = EcgInterpretationEngine().interpret(merged);
      EcgReportService().generateReport(interpretationResult);

      // ── Step 5: Auditable diagnostic analysis ─────────────────────────────
      final auditResult = EcgWaveformAnalyzer().analyzeMetrics(
        heartRateBpm:  merged.ventricularRate?.toInt(),
        prIntervalMs:  merged.prInterval?.toInt(),
        qrsDurationMs: merged.qrsDuration?.toInt(),
        qtcIntervalMs: merged.qtcInterval?.toInt(),
      );

      // ── Step 6: Image waveform analysis (R-peak detection, HR cross-val) ──
      // Runs only if we have the source image path (camera / gallery / PDF render).
      // Non-blocking: failures are swallowed — text results are already validated.
      EcgImageFindings? imageFindings;
      if (imagePath != null) {
        try {
          imageFindings = await EcgImageTraceExtractor().analyze(
            imagePath,
            printedHrBpm: merged.ventricularRate,
          );
        } catch (_) {
          // Image analysis failure is non-fatal
        }
      }

      setState(() {
        _result        = interpretationResult;
        _auditResult   = auditResult;
        _imageFindings = imageFindings;
        _scanState     = _ScanState.parsed;
      });
    } catch (e) {
      setState(() {
        _scanState    = _ScanState.error;
        _errorMessage = 'ECG analysis failed: $e';
      });
    }
  }

  /// Merges spatial and text measurements.
  /// Spatial wins for numeric intervals (more accurate bounding-box extraction).
  /// Text wins for rhythm phrases and ST changes (not in the measurement table).
  EcgMeasurements? _mergeMeasurements(
    EcgMeasurements? spatial,
    EcgMeasurements? text,
  ) {
    if (spatial == null && text == null) return null;
    if (spatial == null) return text;
    if (text == null) return spatial;

    return EcgMeasurements(
      // Spatial wins for interval numerics
      ventricularRate:  spatial.ventricularRate ?? text.ventricularRate,
      prInterval:       spatial.prInterval      ?? text.prInterval,
      qrsDuration:      spatial.qrsDuration     ?? text.qrsDuration,
      qtcBazett:        spatial.qtcBazett        ?? text.qtcBazett,
      qtcFridericia:    spatial.qtcFridericia    ?? text.qtcFridericia,
      rrInterval:       spatial.rrInterval       ?? text.rrInterval,
      qrsAxis:          spatial.qrsAxis          ?? text.qrsAxis,
      pAxis:            spatial.pAxis            ?? text.pAxis,
      tAxis:            spatial.tAxis            ?? text.tAxis,
      // Text wins for rhythm, interpretation phrases, ST changes
      rhythmText:            text.rhythmText         ?? spatial.rhythmText,
      machineInterpretation: text.machineInterpretation,
      stChanges:             text.stChanges.isNotEmpty ? text.stChanges : spatial.stChanges,
      lbbbPresent:           text.lbbbPresent ?? spatial.lbbbPresent,
      rbbbPresent:           text.rbbbPresent ?? spatial.rbbbPresent,
    );
  }

  // ── Source pickers ─────────────────────────────────────────────────────────

  Future<void> _pickCamera() async {
    try {
      final result = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 95,
      );
      if (result == null) return;
      await _runOcrOnFile(result.path);
    } on PlatformException catch (e) {
      final msg = e.code == 'camera_access_denied'
          ? 'Camera permission denied. Please enable it in Settings.'
          : 'Camera error: ${e.message}';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: kStatusRed),
        );
      }
    }
  }

  Future<void> _pickGallery() async {
    try {
      final result = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 95,
      );
      if (result == null) return;
      await _runOcrOnFile(result.path);
    } on PlatformException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gallery error: ${e.message}'),
            backgroundColor: kStatusRed,
          ),
        );
      }
    }
  }

  Future<void> _pickPdf() async {
    final fileResult = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (fileResult == null || fileResult.files.single.path == null) return;
    final pdfPath = fileResult.files.single.path!;

    setState(() {
      _scanState = _ScanState.scanning;
      _errorMessage = null;
    });

    try {
      final document = await PdfDocument.openFile(pdfPath);
      final page = await document.getPage(1);
      final pageImage = await page.render(
        width: page.width * 4,
        height: page.height * 4,
        format: PdfPageImageFormat.jpeg,
        backgroundColor: '#FFFFFF',
      );
      await page.close();
      await document.close();

      if (pageImage == null) {
        setState(() {
          _scanState = _ScanState.error;
          _errorMessage =
              'Failed to render PDF page. The file may be corrupted.';
        });
        return;
      }

      final tempDir = await getTemporaryDirectory();
      final tempFile = File(
        '${tempDir.path}/ecg_pdf_render_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await tempFile.writeAsBytes(pageImage.bytes);

      await _runOcrOnFile(tempFile.path, alreadyLoading: true);

      try {
        await tempFile.delete();
      } catch (_) {}
    } catch (e) {
      setState(() {
        _scanState = _ScanState.error;
        _errorMessage = 'PDF processing failed: $e';
      });
    }
  }

  Future<void> _runOcrOnFile(String filePath,
      {bool alreadyLoading = false}) async {
    if (!alreadyLoading) {
      setState(() {
        _scanState = _ScanState.scanning;
        _errorMessage = null;
      });
    }

    try {
      final ocrResult = await _ocrService.scanFile(filePath);
      if (!mounted) return;
      _rawOcrText = ocrResult.text;
      await _processOcrText(
        ocrResult.text,
        textBlocks: ocrResult.textBlocks, // pass blocks for spatial parsing
        imagePath: filePath,              // pass path for waveform analysis
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _scanState = _ScanState.error;
        _errorMessage = 'OCR failed: $e';
      });
    }
  }

  // ── Philips SCP-ECG import ──────────────────────────────────────────────────

  Future<void> _pickPhilipsFile() async {
    // Check consent — show setup screen if not yet configured
    final configService = PhilipsRdeConfigService();
    final isConfigured  = await configService.isConfigured();

    if (!mounted) return;
    if (!isConfigured) {
      final granted = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => PhilipsRdeConsentScreen(
            onConsentGranted: () {},
          ),
        ),
      );
      if (granted != true) return;
    }

    // File picker: accept .scp (SCP-ECG) and .xml (Philips XML export)
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['scp', 'xml', 'ecg'],
    );
    if (result == null || result.files.single.path == null) return;
    await _processScpEcgFile(result.files.single.path!);
  }

  Future<void> _processScpEcgFile(String filePath) async {
    setState(() {
      _scanState    = _ScanState.scanning;
      _errorMessage = null;
      _ecgSource    = 'philips_scp';
    });

    try {
      final rdeService = OpenMedPhilipsRde();
      final rdeResult  = await rdeService.importLocalFile(filePath);

      if (rdeResult == null) {
        setState(() {
          _scanState    = _ScanState.error;
          _errorMessage = 'Could not parse this SCP-ECG file.';
        });
        return;
      }

      if (!rdeResult.measurements.hasMeaningfulData) {
        setState(() {
          _scanState    = _ScanState.error;
          _errorMessage = 'SCP-ECG file parsed but no measurements could be extracted. '
                         'The file may be compressed (Huffman) or use an unsupported Philips extension.';
        });
        return;
      }

      // Feed directly into interpretation engine — no OCR needed
      final interpretationResult =
          EcgInterpretationEngine().interpret(rdeResult.measurements);
      EcgReportService().generateReport(interpretationResult);

      final auditResult = EcgWaveformAnalyzer().analyzeMetrics(
        heartRateBpm:  rdeResult.measurements.ventricularRate?.toInt(),
        prIntervalMs:  rdeResult.measurements.prInterval?.toInt(),
        qrsDurationMs: rdeResult.measurements.qrsDuration?.toInt(),
        qtcIntervalMs: rdeResult.measurements.qtcInterval?.toInt(),
      );

      setState(() {
        _result        = interpretationResult;
        _auditResult   = auditResult;
        _imageFindings = rdeResult.waveformFindings;
        _scanState     = _ScanState.parsed;
      });
    } on ScpParseException catch (e) {
      setState(() {
        _scanState    = _ScanState.error;
        _errorMessage = 'SCP-ECG parse error: ${e.message}';
      });
    } on PhilipsRdeConsentException catch (e) {
      setState(() {
        _scanState    = _ScanState.error;
        _errorMessage = e.message;
      });
    } catch (e) {
      setState(() {
        _scanState    = _ScanState.error;
        _errorMessage = 'Philips import failed: $e';
      });
    }
  }

  void _resetState() {
    setState(() {
      _scanState           = _ScanState.idle;
      _result              = null;
      _auditResult         = null;
      _imageFindings       = null;
      _ecgSource           = null;
      _rawOcrText          = null;
      _errorMessage        = null;
      _ocrExpanded         = false;
      _auditExpanded       = false;
    });
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('ECG Report Analysis'),
        leading: BackButton(onPressed: () => context.pop()),
      ),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_scanState) {
      case _ScanState.idle:
        return _buildIdleState();
      case _ScanState.scanning:
        return _buildScanningState();
      case _ScanState.parsed:
        return _buildParsedState();
      case _ScanState.error:
        return _buildErrorState();
    }
  }

  // ── Idle: three scan option cards ─────────────────────────────────────────

  Widget _buildIdleState() {
    return SingleChildScrollView(
      key: const ValueKey('idle'),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Import your ECG report',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.grey.shade600,
                ),
          ),
          const SizedBox(height: 20),
          _ScanOptionCard(
            icon: Icons.photo_camera,
            title: 'Scan ECG Report',
            subtitle: 'Use camera to photograph the report',
            onTap: _pickCamera,
          ),
          const SizedBox(height: 12),
          _ScanOptionCard(
            icon: Icons.image_outlined,
            title: 'Select from Gallery',
            subtitle: 'Choose an existing photo',
            onTap: _pickGallery,
          ),
          const SizedBox(height: 12),
          _ScanOptionCard(
            icon: Icons.picture_as_pdf,
            title: 'Import PDF Report',
            subtitle: 'Select a PDF ECG report',
            onTap: _pickPdf,
          ),
          const SizedBox(height: 12),
          _ScanOptionCard(
            icon: Icons.monitor_heart_outlined,
            title: 'Import Philips SCP-ECG',
            subtitle: 'Raw waveform file from Philips cardiograph (.scp)',
            onTap: _pickPhilipsFile,
            accentColor: const Color(0xFF0066CC), // Philips blue
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: kPrimary.withOpacity(0.07),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kPrimary.withOpacity(0.2)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('📋', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Scan your printed ECG machine report. The app reads the measurements from the printed text (rate, intervals, axis, ST changes) and interprets them using ACC/AHA guidelines.',
                    style: TextStyle(
                      fontSize: 13,
                      color: kNavy.withOpacity(0.8),
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Scanning ───────────────────────────────────────────────────────────────

  Widget _buildScanningState() {
    return Center(
      key: const ValueKey('scanning'),
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: kPrimary, strokeWidth: 3),
            const SizedBox(height: 24),
            Text(
              'Analysing ECG report...',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: kNavy,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Extracting and interpreting measurements',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
            ),
          ],
        ),
      ),
    );
  }

  // ── Parsed: results ───────────────────────────────────────────────────────

  Widget _buildParsedState() {
    final result = _result!;
    return Column(
      key: const ValueKey('parsed'),
      children: [
        // View-mode toggle bar
        _buildViewToggle(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Always show summary strip + impression
                EcgSummaryStrip(measurements: result.measurements),
                if (_ecgSource == 'philips_scp') ...[
                  const SizedBox(height: 8),
                  _PhilipsSourceBadge(),
                ],
                const SizedBox(height: 12),
                _buildOverallImpressionCard(result),
                const SizedBox(height: 12),

                // View-mode dependent content
                if (_viewMode == _EcgViewMode.summary) ...[
                  _buildIntervalGaugesCard(result),
                  if (result.measurements.stChanges.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildStLeadGridCard(result),
                  ],
                  if (result.measurements.qrsAxis != null) ...[
                    const SizedBox(height: 12),
                    _buildAxisCompassCard(result),
                  ],
                ],

                if (_viewMode == _EcgViewMode.cardiologist) ...[
                  EcgCardiologistReportCard(
                    measurements: result.measurements,
                    overallImpression: result.overallImpression,
                  ),
                ],

                if (_viewMode == _EcgViewMode.findings) ...[
                  _buildClinicalFindingsCard(result),
                ],

                const SizedBox(height: 12),
                _buildImageFindingsSection(),
                const SizedBox(height: 12),
                _buildAuditTrailSection(),
                const SizedBox(height: 12),
                _buildRawOcrSection(),
                const SizedBox(height: 16),
                _buildFullReportButton(result),
                const SizedBox(height: 12),
                _buildActionButtons(result),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildViewToggle() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: SegmentedButton<_EcgViewMode>(
        style: SegmentedButton.styleFrom(
          backgroundColor: Colors.grey.shade100,
          selectedBackgroundColor: kNavy,
          selectedForegroundColor: Colors.white,
          foregroundColor: kNavy,
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        segments: const [
          ButtonSegment(
            value: _EcgViewMode.summary,
            icon: Icon(Icons.bar_chart, size: 16),
            label: Text('Visual'),
          ),
          ButtonSegment(
            value: _EcgViewMode.cardiologist,
            icon: Icon(Icons.table_chart_outlined, size: 16),
            label: Text('Report'),
          ),
          ButtonSegment(
            value: _EcgViewMode.findings,
            icon: Icon(Icons.medical_services_outlined, size: 16),
            label: Text('Findings'),
          ),
        ],
        selected: {_viewMode},
        onSelectionChanged: (s) => setState(() => _viewMode = s.first),
      ),
    );
  }

  Widget _buildIntervalGaugesCard(EcgInterpretationResult result) {
    final m = result.measurements;
    final gauges = <Widget>[];

    if (m.ventricularRate != null) {
      gauges.add(EcgIntervalGauge.heartRate(
          m.ventricularRate!, m.ventricularRateStatus));
    }
    if (m.prInterval != null) {
      gauges.add(const Divider(height: 16));
      gauges.add(EcgIntervalGauge.prInterval(m.prInterval!, m.prIntervalStatus));
    }
    if (m.qrsDuration != null) {
      gauges.add(const Divider(height: 16));
      gauges.add(EcgIntervalGauge.qrsDuration(m.qrsDuration!, m.qrsDurationStatus));
    }
    if (m.qtcInterval != null) {
      gauges.add(const Divider(height: 16));
      gauges.add(EcgIntervalGauge.qtcInterval(m.qtcInterval!, m.qtcStatus));
    }

    if (gauges.isEmpty) return const SizedBox.shrink();

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'INTERVAL ANALYSIS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: kNavy,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 12),
            ...gauges,
            if (m.rhythmText != null) ...[
              const Divider(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Rhythm',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: kNavy),
                  ),
                  Text(
                    m.rhythmText!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: m.rhythmStatus == EcgValueStatus.critical
                          ? kStatusRed
                          : m.rhythmStatus == EcgValueStatus.abnormal
                              ? kStatusAmber
                              : kStatusGreen,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStLeadGridCard(EcgInterpretationResult result) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: EcgStLeadGrid(stChanges: result.measurements.stChanges),
      ),
    );
  }

  Widget _buildAxisCompassCard(EcgInterpretationResult result) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: EcgAxisCompass(
          axisValue: result.measurements.qrsAxis,
          status: result.measurements.axisStatus,
        ),
      ),
    );
  }

  Widget _buildOverallImpressionCard(EcgInterpretationResult result) {
    final colors = _severityColors(result.overallSeverity);
    final icon = _severityIcon(result.overallSeverity);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.border, width: 1.5),
      ),
      color: colors.background,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Overall Impression',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.text.withOpacity(0.7),
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(icon, style: const TextStyle(fontSize: 28)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    result.overallImpression,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: colors.text,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
            if (result.requiresEmergentAction) ...[
              const SizedBox(height: 12),
              _EmergentBanner(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildClinicalFindingsCard(EcgInterpretationResult result) {
    final sorted = [...result.findings]..sort((a, b) {
        return _findingSeverityOrder(a.severity)
            .compareTo(_findingSeverityOrder(b.severity));
      });

    if (sorted.isEmpty) return const SizedBox.shrink();

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'CLINICAL FINDINGS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: kNavy,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 12),
            ...sorted.map((f) => _buildFindingTile(f)),
          ],
        ),
      ),
    );
  }

  Widget _buildFindingTile(EcgFinding finding) {
    final borderColor = _findingBorderColor(finding.severity);
    final icon = _findingIcon(finding.severity);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: borderColor, width: 3)),
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(8),
          bottomRight: Radius.circular(8),
        ),
        color: borderColor.withOpacity(0.05),
      ),
      child: finding.clinicalAction != null
          ? Theme(
              data: Theme.of(context).copyWith(
                dividerColor: Colors.transparent,
              ),
              child: ExpansionTile(
                tilePadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                leading: Icon(icon, color: borderColor, size: 18),
                title: Text(
                  finding.description,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: kNavy,
                  ),
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(44, 0, 12, 12),
                    child: Text(
                      finding.clinicalAction!,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            )
          : ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              leading: Icon(icon, color: borderColor, size: 18),
              title: Text(
                finding.description,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: kNavy,
                ),
              ),
            ),
    );
  }

  // ── Image waveform findings ────────────────────────────────────────────────

  /// Shows R-peak–derived HR cross-validation and rhythm regularity score.
  /// Only visible if [EcgImageTraceExtractor] produced data.
  Widget _buildImageFindingsSection() {
    final f = _imageFindings;
    if (f == null || !f.hasData) return const SizedBox.shrink();

    final hr       = f.estimatedHrBpm!.round();
    final peaks    = f.rPeakCount ?? 0;
    final dur      = f.analyzedDurationSec;
    final reg      = f.rhythmRegularityScore ?? 0.5;
    final regPct   = (reg * 100).round();

    // HR badge colour
    Color hrColor;
    String hrLabel;
    if (f.hrConfirmed == true) {
      hrColor = kStatusGreen;
      hrLabel = 'Confirmed ✓';
    } else if (f.hrConfirmed == false) {
      hrColor = kStatusAmber;
      hrLabel = 'Discrepancy ⚠';
    } else {
      hrColor = kNavy;
      hrLabel = 'Estimated';
    }

    // Regularity colour
    Color regColor;
    if (reg >= 0.75) regColor = kStatusGreen;
    else if (reg >= 0.45) regColor = kStatusAmber;
    else regColor = kStatusRed;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.show_chart, color: kPrimary, size: 18),
              const SizedBox(width: 6),
              const Text(
                'WAVEFORM IMAGE ANALYSIS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: kNavy,
                  letterSpacing: 0.8,
                ),
              ),
            ]),
            const SizedBox(height: 12),
            // HR row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Image-measured HR',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
                Row(children: [
                  Text('$hr bpm',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: hrColor)),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: hrColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(hrLabel,
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: hrColor)),
                  ),
                ]),
              ],
            ),
            const SizedBox(height: 8),
            // Regularity row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Rhythm regularity',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
                Text('$regPct%',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: regColor)),
              ],
            ),
            if (peaks > 0 && dur != null) ...[
              const SizedBox(height: 6),
              Text(
                '$peaks beats detected over ${dur.toStringAsFixed(1)} s',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
              ),
            ],
            if (f.analysisNote != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: kStatusAmber.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: kStatusAmber.withOpacity(0.3)),
                ),
                child: Text(
                  f.analysisNote!,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade800,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Audit Trail ────────────────────────────────────────────────────────────

  Widget _buildAuditTrailSection() {
    final audit = _auditResult;
    if (audit == null || audit.auditTrail.isEmpty) return const SizedBox.shrink();

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: _auditExpanded,
          onExpansionChanged: (v) => setState(() => _auditExpanded = v),
          leading: const Icon(Icons.fact_check_outlined,
              color: kNavy, size: 20),
          title: const Text(
            'Diagnostic Audit Trail',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: kNavy,
            ),
          ),
          subtitle: Text(
            '${audit.auditTrail.length} evaluation steps',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Status badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _auditStatusColor(audit).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                          color: _auditStatusColor(audit).withOpacity(0.4)),
                    ),
                    child: Text(
                      audit.status,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _auditStatusColor(audit),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Each step
                  ...audit.auditTrail.map((step) => _buildAuditStep(step)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuditStep(String step) {
    final isCritical = step.startsWith('CRITICAL');
    final isWarning  = step.startsWith('WARNING');
    final isPass     = step.startsWith('PASS');
    final isSkip     = step.startsWith('SKIP');
    final isSummary  = step.startsWith('SUMMARY');

    Color dotColor;
    if (isCritical)     dotColor = kStatusRed;
    else if (isWarning) dotColor = kStatusAmber;
    else if (isPass)    dotColor = kStatusGreen;
    else if (isSkip)    dotColor = Colors.grey;
    else if (isSummary) dotColor = kNavy;
    else                dotColor = kPrimary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              step,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: isCritical
                    ? kStatusRed
                    : isWarning
                        ? const Color(0xFFB45309)
                        : Colors.grey.shade800,
                fontWeight: (isCritical || isWarning || isSummary)
                    ? FontWeight.w600
                    : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _auditStatusColor(EcgDiagnosticResult audit) {
    if (audit.status.contains('Critical'))    return kStatusRed;
    if (audit.status.contains('Abnormal'))    return kStatusAmber;
    if (audit.status.contains('Borderline'))  return kPrimary;
    return kStatusGreen;
  }

  Widget _buildRawOcrSection() {
    if (_rawOcrText == null || _rawOcrText!.isEmpty) return const SizedBox.shrink();

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: _ocrExpanded,
          onExpansionChanged: (v) => setState(() => _ocrExpanded = v),
          leading: Icon(Icons.text_snippet_outlined,
              color: Colors.grey.shade500, size: 20),
          title: const Text(
            'Raw OCR Text',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: kNavy,
            ),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SelectableText(
                _rawOcrText!,
                style: const TextStyle(
                  fontSize: 12,
                  fontFamily: 'monospace',
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFullReportButton(EcgInterpretationResult result) {
    return ElevatedButton.icon(
      onPressed: () => _showFullReport(result),
      icon: const Icon(Icons.description_outlined),
      label: const Text('View Full Structured Report'),
      style: ElevatedButton.styleFrom(
        backgroundColor: kNavy,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _showFullReport(EcgInterpretationResult result) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        minChildSize: 0.4,
        builder: (_, controller) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Row(
                  children: [
                    const Text(
                      'Structured ECG Report',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: kNavy,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: SingleChildScrollView(
                  controller: controller,
                  padding: const EdgeInsets.all(20),
                  child: SelectableText(
                    result.structuredReport,
                    style: const TextStyle(
                      fontSize: 13,
                      fontFamily: 'monospace',
                      height: 1.6,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButtons(EcgInterpretationResult result) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _resetState,
            icon: const Icon(Icons.refresh),
            label: const Text('Re-scan'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('ECG report saved')),
              );
            },
            icon: const Icon(Icons.save_outlined),
            label: const Text('Save to Reports'),
            style: ElevatedButton.styleFrom(
              backgroundColor: kPrimary,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ],
    );
  }

  // ── Error ──────────────────────────────────────────────────────────────────

  Widget _buildErrorState() {
    final hasOcr = _rawOcrText != null && _rawOcrText!.trim().isNotEmpty;
    // Show up to 800 chars of raw OCR so the user (or support) can see what
    // ML Kit extracted — critical for diagnosing "doesn't look like ECG" failures.
    final ocrPreview = hasOcr
        ? (_rawOcrText!.length > 800
            ? '${_rawOcrText!.substring(0, 800)}…'
            : _rawOcrText!)
        : null;

    return SingleChildScrollView(
      key: const ValueKey('error'),
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: kStatusRed.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child:
                const Icon(Icons.error_outline, color: kStatusRed, size: 40),
          ),
          const SizedBox(height: 20),
          Text(
            'Analysis Failed',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(color: kNavy),
          ),
          const SizedBox(height: 8),
          Text(
            _errorMessage ?? 'An unknown error occurred.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 28),
          ElevatedButton.icon(
            onPressed: _resetState,
            icon: const Icon(Icons.refresh),
            label: const Text('Try Again'),
          ),
          // ── OCR debug section — helps diagnose scan quality issues ──────────
          if (ocrPreview != null) ...[
            const SizedBox(height: 20),
            Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Row(
                  children: [
                    Icon(Icons.text_snippet_outlined,
                        size: 16, color: Colors.grey.shade500),
                    const SizedBox(width: 6),
                    Text(
                      'What was scanned (${_rawOcrText!.length} chars)',
                      style: TextStyle(
                          fontSize: 12, color: Colors.grey.shade500),
                    ),
                  ],
                ),
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: SelectableText(
                      ocrPreview,
                      style: const TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          height: 1.4),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'If this looks blank or garbled, the scan quality may be too low. '
                    'Try photographing the report in better lighting, or use a higher-quality PDF.',
                    style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade500,
                        height: 1.4),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  _SeverityColors _severityColors(EcgFindingSeverity severity) {
    switch (severity) {
      case EcgFindingSeverity.critical:
        return _SeverityColors(
          background: const Color(0xFFFFF5F5),
          border: kStatusRed,
          text: kStatusRed,
        );
      case EcgFindingSeverity.abnormal:
        return _SeverityColors(
          background: const Color(0xFFFFF8F0),
          border: const Color(0xFFE65100),
          text: const Color(0xFFE65100),
        );
      case EcgFindingSeverity.borderline:
        return _SeverityColors(
          background: const Color(0xFFFFFDE7),
          border: kStatusAmber,
          text: kStatusAmber,
        );
      case EcgFindingSeverity.normal:
        return _SeverityColors(
          background: const Color(0xFFF1F8E9),
          border: kStatusGreen,
          text: kStatusGreen,
        );
    }
  }

  String _severityIcon(EcgFindingSeverity severity) {
    switch (severity) {
      case EcgFindingSeverity.critical:
        return '🔴';
      case EcgFindingSeverity.abnormal:
        return '⚠';
      case EcgFindingSeverity.borderline:
        return '🟡';
      case EcgFindingSeverity.normal:
        return '✅';
    }
  }

  int _findingSeverityOrder(EcgFindingSeverity severity) {
    switch (severity) {
      case EcgFindingSeverity.critical:
        return 0;
      case EcgFindingSeverity.abnormal:
        return 1;
      case EcgFindingSeverity.borderline:
        return 2;
      case EcgFindingSeverity.normal:
        return 3;
    }
  }

  Color _findingBorderColor(EcgFindingSeverity severity) {
    switch (severity) {
      case EcgFindingSeverity.critical:
        return kStatusRed;
      case EcgFindingSeverity.abnormal:
        return kStatusAmber;
      case EcgFindingSeverity.borderline:
        return kPrimary;
      case EcgFindingSeverity.normal:
        return kStatusGreen;
    }
  }

  IconData _findingIcon(EcgFindingSeverity severity) {
    switch (severity) {
      case EcgFindingSeverity.critical:
        return Icons.warning_rounded;
      case EcgFindingSeverity.abnormal:
        return Icons.warning_amber_outlined;
      case EcgFindingSeverity.borderline:
        return Icons.info_outline;
      case EcgFindingSeverity.normal:
        return Icons.check_circle_outline;
    }
  }
}

// ── Data helpers ───────────────────────────────────────────────────────────────

class _SeverityColors {
  final Color background;
  final Color border;
  final Color text;
  const _SeverityColors({
    required this.background,
    required this.border,
    required this.text,
  });
}

// ── Scan option card ───────────────────────────────────────────────────────────

class _ScanOptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? accentColor;

  const _ScanOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final color = accentColor ?? kPrimary;
    return Material(
      color: color.withOpacity(0.06),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: kNavy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Philips source badge ───────────────────────────────────────────────────────

/// Small badge shown in the results header when the ECG was imported from
/// a Philips SCP-ECG file rather than scanned as an image/PDF.
class _PhilipsSourceBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF0066CC).withOpacity(0.1),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFF0066CC).withOpacity(0.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.monitor_heart_outlined,
                  size: 13, color: Color(0xFF0066CC)),
              const SizedBox(width: 5),
              const Text(
                'Philips SCP-ECG — raw waveform import',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0066CC),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Emergent action banner ─────────────────────────────────────────────────────

class _EmergentBanner extends StatefulWidget {
  @override
  State<_EmergentBanner> createState() => _EmergentBannerState();
}

class _EmergentBannerState extends State<_EmergentBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacityAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _opacityAnim = Tween<double>(begin: 0.6, end: 1.0).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacityAnim,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: kStatusRed,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(
          children: [
            Icon(Icons.warning_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'EMERGENT — Notify Cardiologist Immediately',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
