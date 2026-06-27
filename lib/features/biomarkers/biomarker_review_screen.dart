import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../presentation/theme.dart';
import '../../core/models/health_status.dart';
import '../../shared/models/biomarker_result.dart';
import '../../providers/readings_provider.dart';
import '../../core/services/analysis_report_service.dart';
import '../../core/services/openmed_api_service.dart';
import 'biomarker_review_service.dart';

final biomarkerReviewProvider = Provider<BiomarkerReviewService>((ref) {
  return BiomarkerReviewService();
});

class BiomarkerReviewScreen extends ConsumerStatefulWidget {
  final String? initialText;

  const BiomarkerReviewScreen({super.key, this.initialText});

  @override
  ConsumerState<BiomarkerReviewScreen> createState() =>
      _BiomarkerReviewScreenState();
}

class _BiomarkerReviewScreenState extends ConsumerState<BiomarkerReviewScreen> {
  late final TextEditingController _textController;
  List<BiomarkerResult> _results = [];
  late List<bool> _selected;
  bool _ocrExpanded = false;
  bool _isSaving = false;
  ReportAnalysis? _analysis;

  @override
  void initState() {
    super.initState();
    _textController =
        TextEditingController(text: widget.initialText ?? '');
    _selected = [];

    if (widget.initialText != null && widget.initialText!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _parseText());
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  // ── Parse ──────────────────────────────────────────────────────────────────

  void _parseText() {
    final service = ref.read(biomarkerReviewProvider);
    final results = service.parseText(_textController.text);
    setState(() {
      _results = results;
      _selected = List.filled(results.length, true);
    });
    if (results.isNotEmpty) {
      final analysisService = AnalysisReportService();
      setState(() => _analysis = analysisService.generateReport(results));
    }
  }

  // ── Save ───────────────────────────────────────────────────────────────────

  Future<void> _saveSelected() async {
    final toSave = [
      for (int i = 0; i < _results.length; i++)
        if (_selected[i]) _results[i],
    ];
    if (toSave.isEmpty) return;

    setState(() => _isSaving = true);

    final repo = ref.read(readingsRepoProvider);
    final now = DateTime.now();
    for (final item in toSave) {
      await repo.createFromParsed(
        label: item.label,
        canonicalName: item.canonicalName,
        value: item.value,
        unit: item.unit,
        recordedAt: now,
        status: item.status,
      );
    }

    if (!mounted) return;
    setState(() => _isSaving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${toSave.length} reading${toSave.length == 1 ? '' : 's'} saved'),
        backgroundColor: kStatusGreen,
        behavior: SnackBarBehavior.floating,
      ),
    );
    context.go('/');
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  int get _selectedCount => _selected.where((v) => v).length;

  Color _statusColor(HealthStatus status) {
    switch (status) {
      case HealthStatus.normal:
        return kStatusGreen;
      case HealthStatus.caution:
      case HealthStatus.needsReview:
        return kStatusAmber;
      case HealthStatus.high:
        return kStatusRed;
      case HealthStatus.low:
        return kStatusLow;
    }
  }

  Color _statusBg(HealthStatus status) => _statusColor(status).withOpacity(0.12);

  // ── Full report modal ──────────────────────────────────────────────────────

  void _showFullReport(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        minChildSize: 0.4,
        expand: false,
        builder: (_, controller) => Column(
          children: [
            Container(
              height: 4,
              width: 40,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Icon(Icons.summarize_outlined, color: kPrimary),
                  const SizedBox(width: 8),
                  const Text('Full Analysis Report', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const Spacer(),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: SingleChildScrollView(
                controller: controller,
                padding: const EdgeInsets.all(16),
                child: SelectableText(
                  _analysis!.plainTextSummary,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 13, height: 1.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Review Biomarkers'),
        leading: BackButton(onPressed: () => context.pop()),
      ),
      body: Column(
        children: [
          Expanded(child: _buildScrollable()),
          _buildBottomBar(),
        ],
      ),
    );
  }

  Widget _buildScrollable() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildOcrSection(),
          const SizedBox(height: 16),
          if (_analysis != null && _analysis!.totalFound > 0)
            Card(
              margin: const EdgeInsets.fromLTRB(0, 0, 0, 12),
              color: const Color(0xFFF0F7FF),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(Icons.analytics_outlined, color: kPrimary, size: 20),
                      const SizedBox(width: 8),
                      const Text('Analysis Summary', style: TextStyle(fontWeight: FontWeight.bold, color: kNavy, fontSize: 15)),
                    ]),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _StatusChip('${_analysis!.normalCount} Normal', kStatusGreen),
                        if (_analysis!.cautionCount > 0) _StatusChip('${_analysis!.cautionCount} Borderline', kStatusAmber),
                        if (_analysis!.highCount > 0) _StatusChip('${_analysis!.highCount} High', kStatusRed),
                        if (_analysis!.lowCount > 0) _StatusChip('${_analysis!.lowCount} Low', kStatusLow),
                      ],
                    ),
                    if (_analysis!.sections.any((s) => s.headline != null)) ...[
                      const SizedBox(height: 12),
                      const Text('Key Findings', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: kNavy)),
                      const SizedBox(height: 4),
                      ..._analysis!.sections
                          .where((s) => s.headline != null)
                          .map((s) => Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('• ', style: TextStyle(color: kStatusAmber, fontWeight: FontWeight.bold)),
                                    Expanded(child: Text(s.headline!, style: const TextStyle(fontSize: 13, color: Color(0xFF333333)))),
                                  ],
                                ),
                              )),
                    ],
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: () => _showFullReport(context),
                      child: const Text('View full report →', style: TextStyle(color: kPrimary, fontWeight: FontWeight.w500, fontSize: 13)),
                    ),
                  ],
                ),
              ),
            ),
          _buildResultsSection(),
        ],
      ),
    );
  }

  // ── OCR collapsible section ────────────────────────────────────────────────

  Widget _buildOcrSection() {
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _ocrExpanded = !_ocrExpanded),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  const Icon(Icons.text_snippet_outlined, color: kPrimary, size: 20),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Edit OCR Text',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: kNavy,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  Icon(
                    _ocrExpanded ? Icons.expand_less : Icons.expand_more,
                    color: Colors.grey.shade500,
                  ),
                ],
              ),
            ),
          ),
          if (_ocrExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _textController,
                    maxLines: 8,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                    decoration: const InputDecoration(
                      hintText: 'Paste or edit OCR extracted text here...',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _parseText,
                    icon: const Icon(Icons.science_outlined, size: 18),
                    label: const Text('Parse Again'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kTeal,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ── Results section (grouped by clinical panel) ───────────────────────────

  Widget _buildResultsSection() {
    if (_results.isEmpty) return _buildEmptyResults();

    // Use analysis sections for grouping when available, else flat list
    if (_analysis != null && _analysis!.sections.isNotEmpty) {
      return _buildGroupedResults();
    }
    return _buildFlatResults();
  }

  Widget _buildGroupedResults() {
    // Build a lookup: canonicalName → index in _results (for checkbox state)
    final indexByCanonical = <String, int>{};
    for (int i = 0; i < _results.length; i++) {
      indexByCanonical[_results[i].canonicalName] = i;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header row
        Row(children: [
          Text(
            '${_results.length} biomarker${_results.length == 1 ? '' : 's'} in ${_analysis!.sections.length} panel${_analysis!.sections.length == 1 ? '' : 's'}',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Colors.grey.shade600),
          ),
          const Spacer(),
          TextButton(onPressed: () => setState(() => _selected = List.filled(_results.length, true)), child: const Text('All')),
          TextButton(onPressed: () => setState(() => _selected = List.filled(_results.length, false)), child: const Text('None')),
        ]),
        const SizedBox(height: 4),
        // Sections
        for (final section in _analysis!.sections) ...[
          _buildSectionHeader(section),
          for (final biomarker in section.biomarkers)
            if (indexByCanonical.containsKey(biomarker.canonicalName))
              _buildBiomarkerCard(indexByCanonical[biomarker.canonicalName]!),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _buildSectionHeader(ReportSection section) {
    final hasAlert = section.headline != null;
    return Container(
      margin: const EdgeInsets.only(top: 12, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: kNavy,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(section.title, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
            ),
            Expanded(child: Container(height: 1, margin: const EdgeInsets.only(left: 8), color: Colors.grey.shade200)),
          ]),
          if (hasAlert)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.info_outline, size: 14, color: kStatusAmber),
                const SizedBox(width: 4),
                Expanded(child: Text(section.headline!, style: const TextStyle(fontSize: 12, color: kStatusAmber, fontWeight: FontWeight.w600))),
              ]),
            ),
        ],
      ),
    );
  }

  Widget _buildFlatResults() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Text('${_results.length} biomarker${_results.length == 1 ? '' : 's'} detected',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Colors.grey.shade600)),
          const Spacer(),
          TextButton(onPressed: () => setState(() => _selected = List.filled(_results.length, true)), child: const Text('Select All')),
          TextButton(onPressed: () => setState(() => _selected = List.filled(_results.length, false)), child: const Text('None')),
        ]),
        const SizedBox(height: 4),
        ...List.generate(_results.length, (i) => _buildBiomarkerCard(i)),
      ],
    );
  }

  Widget _buildEmptyResults() {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(
          children: [
            Icon(Icons.search_off_outlined, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'No biomarkers detected',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: kNavy),
            ),
            const SizedBox(height: 8),
            Text(
              'Try editing the OCR text and re-parsing.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => setState(() => _ocrExpanded = true),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Edit OCR Text'),
              style: ElevatedButton.styleFrom(backgroundColor: kTeal),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBiomarkerCard(int index) {
    final item = _results[index];
    final statusColor = _statusColor(item.status);
    final statusBg = _statusBg(item.status);
    final isNeedsReview = item.status == HealthStatus.needsReview;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Needs-review banner
          if (isNeedsReview)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: kStatusAmber.withOpacity(0.12),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  topRight: Radius.circular(12),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      color: kStatusAmber, size: 16),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      '⚠ Needs Review — check this value before saving',
                      style: TextStyle(
                        color: kStatusAmber,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Checkbox
                Checkbox(
                  value: _selected[index],
                  onChanged: (v) =>
                      setState(() => _selected[index] = v ?? false),
                  activeColor: kPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 8),

                // Name + value
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: kNavy,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            '${item.value}${item.unit.isNotEmpty ? ' ${item.unit}' : ''}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: kNavy,
                            ),
                          ),
                          if (item.flag != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: statusColor.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: statusColor.withOpacity(0.4)),
                              ),
                              child: Text(
                                item.flag!,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: statusColor,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (item.referenceRange != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Ref: ${item.referenceRange}',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                        ),
                      ],
                    ],
                  ),
                ),

                // Status chip
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    item.status.displayName,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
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

  // ── Bottom bar ─────────────────────────────────────────────────────────────

  Widget _buildBottomBar() {
    final count = _selectedCount;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              // Cancel
              OutlinedButton(
                onPressed: () => context.pop(),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 12),

              // Confirm & save
              Expanded(
                child: ElevatedButton(
                  onPressed: count > 0 && !_isSaving ? _saveSelected : null,
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          count > 0
                              ? 'Confirm & Save $count reading${count == 1 ? '' : 's'}'
                              : 'No readings selected',
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FutureBuilder<bool>(
              future: OpenMedApiService().hasUserConsent(),
              builder: (context, snap) {
                return OutlinedButton.icon(
                  onPressed: () async {
                    final hasConsent = snap.data ?? false;
                    if (!hasConsent) {
                      context.push('/api-consent');
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('OpenMed AI analysis running...'),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.biotech_outlined, size: 16),
                  label: Text(
                    snap.data == true ? 'OpenMed AI' : 'Enable OpenMed AI',
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const _StatusChip(this.label, this.color);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Text(label, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
      );
}
