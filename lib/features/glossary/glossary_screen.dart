import 'package:flutter/material.dart';
import '../../core/data/medical_glossary.dart';
import '../../presentation/theme.dart';

class GlossaryScreen extends StatefulWidget {
  const GlossaryScreen({super.key});

  @override
  State<GlossaryScreen> createState() => _GlossaryScreenState();
}

class _GlossaryScreenState extends State<GlossaryScreen> {
  final TextEditingController _searchController = TextEditingController();
  GlossaryCategory? _selectedCategory;
  List<GlossaryEntry> _displayed = kMedicalGlossary;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_applyFilters);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _applyFilters() {
    var results = searchGlossary(_searchController.text);
    if (_selectedCategory != null) {
      results = results.where((e) => e.category == _selectedCategory).toList();
    }
    setState(() => _displayed = results);
  }

  void _selectCategory(GlossaryCategory? cat) {
    setState(() => _selectedCategory = cat);
    _applyFilters();
  }

  Color _categoryColor(GlossaryCategory cat) {
    switch (cat) {
      case GlossaryCategory.bloodBiomarker:   return kPrimary;
      case GlossaryCategory.ecgTerm:          return kNavy;
      case GlossaryCategory.ecgPattern:       return const Color(0xFF7B1FA2);
      case GlossaryCategory.ecgArrhythmia:    return kStatusRed;
      case GlossaryCategory.calculatedMetric: return kTeal;
    }
  }

  String _categoryLabel(GlossaryCategory cat) {
    switch (cat) {
      case GlossaryCategory.bloodBiomarker:   return 'Blood Test';
      case GlossaryCategory.ecgTerm:          return 'ECG Term';
      case GlossaryCategory.ecgPattern:       return 'ECG Pattern';
      case GlossaryCategory.ecgArrhythmia:    return 'Arrhythmia';
      case GlossaryCategory.calculatedMetric: return 'Calculated';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Medical Glossary'),
        backgroundColor: kNavy,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search biomarkers, ECG terms…',
                prefixIcon: const Icon(Icons.search, color: kPrimary),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _applyFilters();
                        },
                      )
                    : null,
                filled: true,
                fillColor: const Color(0xFFF0F4F8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChip(label: 'All', selected: _selectedCategory == null, color: kPrimary, onTap: () => _selectCategory(null)),
                  const SizedBox(width: 8),
                  for (final cat in GlossaryCategory.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _FilterChip(
                        label: _categoryLabel(cat),
                        selected: _selectedCategory == cat,
                        color: _categoryColor(cat),
                        onTap: () => _selectCategory(cat),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _displayed.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.search_off, size: 48, color: Colors.grey),
                        const SizedBox(height: 12),
                        Text('No results for "${_searchController.text}"',
                            style: const TextStyle(color: Colors.grey, fontSize: 15)),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 80),
                    itemCount: _displayed.length,
                    itemBuilder: (context, index) {
                      final entry = _displayed[index];
                      return _GlossaryTile(
                        entry: entry,
                        categoryColor: _categoryColor(entry.category),
                        categoryLabel: _categoryLabel(entry.category),
                      );
                    },
                  ),
          ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Showing ${_displayed.length} of ${kMedicalGlossary.length} terms',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _FilterChip({required this.label, required this.selected, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? color : color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(selected ? 1 : 0.3)),
        ),
        child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: selected ? Colors.white : color)),
      ),
    );
  }
}

class _GlossaryTile extends StatelessWidget {
  final GlossaryEntry entry;
  final Color categoryColor;
  final String categoryLabel;

  const _GlossaryTile({required this.entry, required this.categoryColor, required this.categoryLabel});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        leading: Container(
          width: 6,
          height: 40,
          decoration: BoxDecoration(color: categoryColor, borderRadius: BorderRadius.circular(3)),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(entry.term, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: kNavy)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: categoryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: categoryColor.withOpacity(0.3)),
              ),
              child: Text(categoryLabel, style: TextStyle(fontSize: 10, color: categoryColor, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        subtitle: Text(
          entry.definition.length > 80 ? '${entry.definition.substring(0, 80)}…' : entry.definition,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        children: [
          if (entry.aliases.isNotEmpty) ...[
            Wrap(
              spacing: 6, runSpacing: 4,
              children: entry.aliases.map((a) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Text(a, style: const TextStyle(fontSize: 11, color: Colors.black87)),
              )).toList(),
            ),
            const SizedBox(height: 10),
          ],
          Text(entry.definition, style: const TextStyle(fontSize: 13, height: 1.5)),
          if (entry.normalRange != null) ...[
            const SizedBox(height: 8),
            _InfoRow(icon: '📏', label: 'Normal', value: entry.normalRange!, color: kStatusGreen),
          ],
          if (entry.unit != null) ...[
            const SizedBox(height: 4),
            _InfoRow(icon: '📐', label: 'Unit', value: entry.unit!, color: kNavy),
          ],
          if (entry.whyItMatters != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: kPrimary.withOpacity(0.05),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: kPrimary.withOpacity(0.15)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('💡 ', style: TextStyle(fontSize: 13)),
                  Expanded(child: Text(entry.whyItMatters!, style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, height: 1.4))),
                ],
              ),
            ),
          ],
          if (entry.highMeaning != null) ...[
            const SizedBox(height: 8),
            _InfoRow(icon: '↑', label: 'If elevated', value: entry.highMeaning!, color: kStatusRed),
          ],
          if (entry.lowMeaning != null) ...[
            const SizedBox(height: 4),
            _InfoRow(icon: '↓', label: 'If low', value: entry.lowMeaning!, color: kStatusLow),
          ],
          if (entry.relatedTerms != null) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('🔗 ', style: TextStyle(fontSize: 12)),
                Expanded(
                  child: Text('See also: ${entry.relatedTerms}',
                    style: TextStyle(fontSize: 12, color: kPrimary, fontStyle: FontStyle.italic)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String icon;
  final String label;
  final String value;
  final Color color;

  const _InfoRow({required this.icon, required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$icon ', style: const TextStyle(fontSize: 13)),
        Text('$label: ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
        Expanded(child: Text(value, style: TextStyle(fontSize: 12, color: color.withOpacity(0.85)))),
      ],
    );
  }
}
