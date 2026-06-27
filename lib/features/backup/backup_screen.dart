import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/backup/backup_service.dart';
import '../../presentation/theme.dart';
import '../../providers/readings_provider.dart';
import '../../shared/models/reading.dart';

// ── Provider ──────────────────────────────────────────────────────────────────

final _backupServiceProvider = Provider<BackupService>((ref) => BackupService());

// ── Screen ────────────────────────────────────────────────────────────────────

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _exportLoading = false;
  bool _importLoading = false;

  // ── Export ─────────────────────────────────────────────────────────────────

  Future<void> _exportBackup() async {
    setState(() => _exportLoading = true);

    try {
      final repo = ref.read(readingsRepoProvider);
      final readings = repo.getAll();

      final payload = {
        'readings': readings.map((r) => r.toMap()).toList(),
      };

      final backupService = ref.read(_backupServiceProvider);
      final encrypted = backupService.exportBackup(payload);

      // Write to a temp file
      final tmpDir = await getTemporaryDirectory();
      final timestamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .replaceAll('.', '-');
      final filePath = '${tmpDir.path}/myhealthnumbers_$timestamp.myhealthbackup';
      final file = File(filePath);
      await file.writeAsString(encrypted, flush: true);

      // Share via system share sheet
      await Share.shareXFiles(
        [XFile(filePath, mimeType: 'application/octet-stream')],
        subject: 'MyHealthNumbers Backup',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Backup exported successfully'),
            backgroundColor: kTeal,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Export failed: $e'),
            backgroundColor: Colors.red.shade600,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exportLoading = false);
    }
  }

  // ── Import ─────────────────────────────────────────────────────────────────

  Future<void> _importBackup() async {
    // Confirm before importing
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import Backup'),
        content: const Text(
          'This will add the imported readings to your existing data. '
          'No existing readings will be deleted.\n\nContinue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _importLoading = true);

    try {
      // Pick file
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: false,
        withData: false,
        withReadStream: false,
      );

      if (result == null || result.files.isEmpty) {
        if (mounted) setState(() => _importLoading = false);
        return;
      }

      final path = result.files.single.path;
      if (path == null) throw Exception('Could not access the selected file.');

      final contents = await File(path).readAsString();

      final backupService = ref.read(_backupServiceProvider);
      final Map<String, dynamic> data = backupService.importBackup(contents);

      final rawReadings = data['readings'] as List<dynamic>? ?? [];
      final repo = ref.read(readingsRepoProvider);

      int importedCount = 0;
      for (final raw in rawReadings) {
        if (raw is Map) {
          final reading = Reading.fromMap(Map<String, Object?>.from(raw));
          await repo.addReading(reading);
          importedCount++;
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Imported $importedCount reading(s) successfully'),
            backgroundColor: kTeal,
          ),
        );
      }
    } on FileSystemException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not read file: ${e.message}'),
            backgroundColor: Colors.red.shade600,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Import failed: $e'),
            backgroundColor: Colors.red.shade600,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _importLoading = false);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Restore')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Info card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: kPrimary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.lock_outline,
                          color: kPrimary, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Your data stays on your device',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: kNavy,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Exporting creates an encrypted backup file that only '
                            'MyHealthNumbers can read. Share it to a safe location '
                            'such as Files or cloud storage.',
                            style: TextStyle(
                                fontSize: 13, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 28),

            // Export section
            _SectionHeader(title: 'Export'),
            const SizedBox(height: 12),
            Text(
              'Creates an encrypted .myhealthbackup file and opens the share sheet '
              'so you can save or send it.',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _exportLoading ? null : _exportBackup,
              icon: _exportLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.ios_share),
              label: Text(_exportLoading ? 'Exporting…' : 'Export Backup'),
            ),

            const SizedBox(height: 36),

            // Import section
            _SectionHeader(title: 'Restore'),
            const SizedBox(height: 12),
            Text(
              'Select a .myhealthbackup file to import its readings into the app. '
              'Existing readings are not overwritten.',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _importLoading ? null : _importBackup,
              icon: _importLoading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: kPrimary),
                    )
                  : const Icon(Icons.restore),
              label: Text(_importLoading ? 'Importing…' : 'Import Backup'),
            ),

            const SizedBox(height: 48),

            // Privacy note
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.privacy_tip_outlined,
                      size: 18, color: Colors.grey.shade500),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Privacy note: MyHealthNumbers does not upload your data to '
                      'any server. All readings and backups remain on your device '
                      'unless you explicitly share them.',
                      style: TextStyle(
                          fontSize: 12, color: Colors.grey.shade600, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Section header ────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: kTeal,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: Divider(color: Colors.grey.shade200)),
      ],
    );
  }
}
