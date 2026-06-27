import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';

import '../../presentation/theme.dart';
import 'ocr_service.dart';
import 'google_mlkit_ocr_provider.dart';
import 'mock_ocr_provider.dart';
import 'ocr_manager.dart';
import '../ecg/ecg_parser_service.dart';

final _ocrProvider = Provider<OcrService>((ref) {
  final manager = OcrManager(
    primaryProvider: GoogleMlKitOcrProvider(),
    fallbackProvider: MockOcrProvider(
      mockText: 'HbA1c 5.2 %\nHOMA-IR 2.0\nGlucose 5.4 mmol/L',
      mockConfidence: 0.80,
    ),
    cloudFallbackOptIn: false,
  );
  return OcrService(manager);
});

enum _ScanState { idle, scanning, scanned, error }

class OcrScreen extends ConsumerStatefulWidget {
  const OcrScreen({super.key});

  @override
  ConsumerState<OcrScreen> createState() => _OcrScreenState();
}

class _OcrScreenState extends ConsumerState<OcrScreen> {
  _ScanState _state = _ScanState.idle;
  String _resultText = '';
  double _confidence = 0.0;
  String _errorMessage = '';

  final ImagePicker _imagePicker = ImagePicker();

  // ── Source pickers ─────────────────────────────────────────────────────────

  Future<void> _pickCamera() async {
    try {
      final result = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 95,
      );
      if (result == null) return;
      await _runOcr(result.path);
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
      await _runOcr(result.path);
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
      _state = _ScanState.scanning;
      _errorMessage = '';
    });

    try {
      // Render first page of PDF at ~300 DPI equivalent (scale 4× from 72 DPI)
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
          _state = _ScanState.error;
          _errorMessage = 'Failed to render PDF page. The file may be corrupted.';
        });
        return;
      }

      // Save rendered image to a temp file
      final tempDir = await getTemporaryDirectory();
      final tempFile = File(
        '${tempDir.path}/mhn_pdf_render_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await tempFile.writeAsBytes(pageImage.bytes);

      await _runOcr(tempFile.path, alreadyLoading: true);

      // Clean up temp file after OCR
      try {
        await tempFile.delete();
      } catch (_) {}
    } catch (e) {
      setState(() {
        _state = _ScanState.error;
        _errorMessage = 'PDF processing failed: $e';
      });
    }
  }

  // ── Core OCR runner ────────────────────────────────────────────────────────

  Future<void> _runOcr(String filePath, {bool alreadyLoading = false}) async {
    if (!alreadyLoading) {
      setState(() {
        _state = _ScanState.scanning;
        _resultText = '';
        _confidence = 0.0;
        _errorMessage = '';
      });
    }

    final service = ref.read(_ocrProvider);
    try {
      final ocrResult = await service.scanFile(filePath);
      if (!mounted) return;
      setState(() {
        _resultText = ocrResult.text;
        _confidence = ocrResult.confidence;
        _state = _ScanState.scanned;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _state = _ScanState.error;
        _errorMessage = 'OCR failed: $e';
      });
    }
  }

  void _resetState() {
    setState(() {
      _state = _ScanState.idle;
      _resultText = '';
      _confidence = 0.0;
      _errorMessage = '';
    });
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  Color _confidenceColor(double conf) {
    if (conf >= 0.80) return kStatusGreen;
    if (conf >= 0.60) return kStatusAmber;
    return kStatusRed;
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Scan Lab Report'),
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
    switch (_state) {
      case _ScanState.idle:
        return _buildIdleState();
      case _ScanState.scanning:
        return _buildScanningState();
      case _ScanState.scanned:
        return _buildScannedState();
      case _ScanState.error:
        return _buildErrorState();
    }
  }

  // ── Idle: three source cards ───────────────────────────────────────────────

  Widget _buildIdleState() {
    return SingleChildScrollView(
      key: const ValueKey('idle'),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Choose how to import your lab report',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.grey.shade600,
                ),
          ),
          const SizedBox(height: 20),
          _SourceCard(
            icon: Icons.photo_camera,
            iconColor: kPrimary,
            title: 'Take Photo',
            subtitle: 'Photograph your lab report',
            onTap: _pickCamera,
          ),
          const SizedBox(height: 12),
          _SourceCard(
            icon: Icons.photo_library,
            iconColor: kTeal,
            title: 'Choose from Gallery',
            subtitle: 'Select an image or photo',
            onTap: _pickGallery,
          ),
          const SizedBox(height: 12),
          _SourceCard(
            icon: Icons.picture_as_pdf,
            iconColor: kStatusRed,
            title: 'Import PDF',
            subtitle: 'Select a PDF document',
            onTap: _pickPdf,
          ),
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline, size: 14, color: Colors.grey.shade500),
              const SizedBox(width: 6),
              Text(
                'OCR runs entirely on-device',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
              ),
            ],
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
            const CircularProgressIndicator(
              color: kPrimary,
              strokeWidth: 3,
            ),
            const SizedBox(height: 24),
            Text(
              'Scanning document...',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: kNavy,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'This may take a few seconds',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
            ),
          ],
        ),
      ),
    );
  }

  // ── Scanned: result card ───────────────────────────────────────────────────

  Widget _buildScannedState() {
    final confColor = _confidenceColor(_confidence);
    final confPct = (_confidence * 100).toStringAsFixed(0);
    final preview = _resultText.length > 300
        ? '${_resultText.substring(0, 300)}…'
        : _resultText;

    return SingleChildScrollView(
      key: const ValueKey('scanned'),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Confidence badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: confColor.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: confColor.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Icon(
                  _confidence >= 0.80
                      ? Icons.check_circle_outline
                      : _confidence >= 0.60
                          ? Icons.info_outline
                          : Icons.warning_amber_outlined,
                  color: confColor,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Confidence: $confPct%',
                        style: TextStyle(
                          color: confColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      if (_confidence < 0.60)
                        const Text(
                          'Low confidence — review the extracted text carefully',
                          style: TextStyle(fontSize: 12),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Text preview card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Extracted Text Preview',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Colors.grey.shade600,
                          letterSpacing: 0.5,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    preview.isEmpty ? 'No text detected in document.' : preview,
                    style: const TextStyle(
                      fontSize: 13,
                      fontFamily: 'monospace',
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Primary action
          ElevatedButton.icon(
            onPressed: _resultText.isNotEmpty
                ? () => context.push('/biomarker-review', extra: _resultText)
                : null,
            icon: const Icon(Icons.biotech_outlined),
            label: const Text('Review Biomarkers'),
            style: ElevatedButton.styleFrom(
              backgroundColor: kPrimary,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
          if (EcgParserService().looksLikeEcgReport(_resultText))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.monitor_heart_outlined),
                label: const Text('Interpret as ECG Report'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: kNavy,
                  side: BorderSide(color: kNavy.withOpacity(0.4)),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => context.push('/ecg', extra: _resultText),
              ),
            ),
          const SizedBox(height: 12),

          // Secondary action
          OutlinedButton.icon(
            onPressed: _resetState,
            icon: const Icon(Icons.refresh),
            label: const Text('Scan Again'),
          ),
        ],
      ),
    );
  }

  // ── Error ──────────────────────────────────────────────────────────────────

  Widget _buildErrorState() {
    return Center(
      key: const ValueKey('error'),
      child: Padding(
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
              child: const Icon(Icons.error_outline, color: kStatusRed, size: 40),
            ),
            const SizedBox(height: 20),
            Text(
              'Scan Failed',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(color: kNavy),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              onPressed: _resetState,
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Reusable source card widget ────────────────────────────────────────────────

class _SourceCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SourceCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor, size: 26),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: kNavy,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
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
