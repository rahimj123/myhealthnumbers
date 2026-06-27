import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/security/app_lock.dart';
import '../../presentation/theme.dart';
import '../../providers/readings_provider.dart';

// ── Screen ────────────────────────────────────────────────────────────────────

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _biometricEnabled = false;
  bool _autoLockEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final service = ref.read(localSecurityServiceProvider);
    final biometric = await service.isBiometricEnabled();
    final autoLock = await service.isAutoLockEnabled();
    if (mounted) {
      setState(() {
        _biometricEnabled = biometric;
        _autoLockEnabled = autoLock;
      });
    }
  }

  // ── PIN dialog ─────────────────────────────────────────────────────────────

  Future<void> _showSetPinDialog() async {
    final controller = TextEditingController();
    final confirmController = TextEditingController();
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Text('Set App Lock PIN'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(
                    labelText: 'New PIN (4–6 digits)',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: confirmController,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: InputDecoration(
                    labelText: 'Confirm PIN',
                    counterText: '',
                    errorText: errorText,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final pin = controller.text.trim();
                  final confirm = confirmController.text.trim();

                  if (pin.length < 4 || pin.length > 6) {
                    setDialogState(
                        () => errorText = 'PIN must be 4–6 digits');
                    return;
                  }
                  if (pin != confirm) {
                    setDialogState(() => errorText = 'PINs do not match');
                    return;
                  }

                  final service = ref.read(localSecurityServiceProvider);
                  await service.savePin(pin);
                  if (ctx.mounted) Navigator.of(ctx).pop();

                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('PIN saved successfully'),
                        backgroundColor: kTeal,
                      ),
                    );
                  }
                },
                child: const Text('Save'),
              ),
            ],
          );
        });
      },
    );
  }

  // ── Toggle biometric ───────────────────────────────────────────────────────

  Future<void> _toggleBiometric(bool value) async {
    final service = ref.read(localSecurityServiceProvider);
    await service.setBiometricEnabled(value);
    setState(() => _biometricEnabled = value);
  }

  // ── Toggle auto-lock ───────────────────────────────────────────────────────

  Future<void> _toggleAutoLock(bool value) async {
    final service = ref.read(localSecurityServiceProvider);
    await service.setAutoLockEnabled(value);
    ref.read(appLockProvider.notifier).resetTimer();
    setState(() => _autoLockEnabled = value);
  }

  // ── Future feature dialog ──────────────────────────────────────────────────

  Future<void> _showFutureFeatureDialog({
    required String title,
    required String body,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  // ── Privacy policy dialog ──────────────────────────────────────────────────

  Future<void> _showPrivacyDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Privacy Policy'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _privacyParagraph(
                'Data Storage',
                'All health data is stored exclusively on your device in an '
                'encrypted SQLite database. No data is transmitted to any '
                'external server or third-party service.',
              ),
              _privacyParagraph(
                'OCR & Document Scanning',
                'Documents scanned for biomarker extraction are processed '
                'locally on-device using Google ML Kit. No document images '
                'are uploaded or retained beyond the active session.',
              ),
              _privacyParagraph(
                'Backups',
                'Exported backup files are encrypted. You choose where to '
                'store or share them. MyHealthNumbers cannot access files '
                'you store in external locations.',
              ),
              _privacyParagraph(
                'Permissions',
                'Camera permission is used only for document scanning. '
                'Notification permission is used only for health reminders '
                'you configure. Neither is used for tracking or analytics.',
              ),
              _privacyParagraph(
                'Contact',
                'Questions? Contact us at support@myhealthnumbers.app',
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _privacyParagraph(String heading, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(heading,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 13, color: kNavy)),
          const SizedBox(height: 4),
          Text(body,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700, height: 1.45)),
        ],
      ),
    );
  }

  // ── Open source dialog ─────────────────────────────────────────────────────

  Future<void> _showOpenSourceDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Open Source'),
        content: Text(
          'MyHealthNumbers is built on open-source components including '
          'Flutter, Riverpod, SyncFusion Community Charts, sqflite, '
          'flutter_local_notifications, share_plus, and others. '
          'Licenses for each package are available via the Flutter '
          'LicenseRegistry or in the respective package repositories.',
          style: TextStyle(fontSize: 13, color: Colors.grey.shade700, height: 1.45),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          // ── SECURITY ──────────────────────────────────────────────────────
          _SectionHeader(title: 'Security'),
          ListTile(
            leading: const Icon(Icons.pin_outlined, color: kPrimary),
            title: const Text('App Lock PIN'),
            subtitle: const Text('Set a 4–6 digit PIN to protect your data'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showSetPinDialog,
          ),
          const Divider(height: 1, indent: 16),
          SwitchListTile(
            secondary: const Icon(Icons.fingerprint, color: kPrimary),
            title: const Text('Biometric Unlock'),
            subtitle: const Text('Use fingerprint or face ID'),
            value: _biometricEnabled,
            onChanged: _toggleBiometric,
            activeColor: kPrimary,
          ),
          const Divider(height: 1, indent: 16),
          SwitchListTile(
            secondary: const Icon(Icons.lock_clock_outlined, color: kPrimary),
            title: const Text('Auto-Lock on Idle'),
            subtitle: const Text('Lock app after 2 minutes of inactivity'),
            value: _autoLockEnabled,
            onChanged: _toggleAutoLock,
            activeColor: kPrimary,
          ),

          // ── DATA ──────────────────────────────────────────────────────────
          _SectionHeader(title: 'Data'),
          ListTile(
            leading: const Icon(Icons.ios_share, color: kTeal),
            title: const Text('Export Backup'),
            subtitle: const Text('Save an encrypted backup file'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/backup'),
          ),
          const Divider(height: 1, indent: 16),
          ListTile(
            leading: const Icon(Icons.restore, color: kTeal),
            title: const Text('Import Backup'),
            subtitle: const Text('Restore readings from a backup file'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/backup'),
          ),

          // ── ADVANCED ──────────────────────────────────────────────────────
          _SectionHeader(title: 'Advanced'),
          ListTile(
            leading: Icon(Icons.document_scanner_outlined,
                color: Colors.grey.shade400),
            title: Text('Advanced Extraction',
                style: TextStyle(color: Colors.grey.shade500)),
            subtitle: Text('MinerU / InternVL — coming soon',
                style: TextStyle(color: Colors.grey.shade400, fontSize: 12)),
            trailing: Icon(Icons.chevron_right, color: Colors.grey.shade300),
            onTap: () => _showFutureFeatureDialog(
              title: 'Advanced Extraction',
              body: 'Advanced document extraction powered by MinerU and '
                  'InternVL will run entirely on your local device via a '
                  'local inference server. This feature is in development '
                  'and not yet available. Your data will never leave your device.',
            ),
          ),
          const Divider(height: 1, indent: 16),
          ListTile(
            leading:
                Icon(Icons.hub_outlined, color: Colors.grey.shade400),
            title: Text('AI Reasoning Endpoint',
                style: TextStyle(color: Colors.grey.shade500)),
            subtitle: Text('Local server endpoint — coming soon',
                style: TextStyle(color: Colors.grey.shade400, fontSize: 12)),
            trailing: Icon(Icons.chevron_right, color: Colors.grey.shade300),
            onTap: () => _showFutureFeatureDialog(
              title: 'AI Reasoning Endpoint',
              body: 'A configurable local AI reasoning endpoint will allow '
                  'on-device inference for biomarker interpretation and '
                  'health insights. This feature is in development. '
                  'All processing will remain on your device — no data '
                  'is sent to cloud services.',
            ),
          ),

          // ── ABOUT ─────────────────────────────────────────────────────────
          _SectionHeader(title: 'About'),
          ListTile(
            leading: const Icon(Icons.info_outline, color: kNavy),
            title: const Text('Version'),
            trailing: Text(
              '1.0.0',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
            ),
          ),
          const Divider(height: 1, indent: 16),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined, color: kNavy),
            title: const Text('Privacy Policy'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showPrivacyDialog,
          ),
          const Divider(height: 1, indent: 16),
          ListTile(
            leading: const Icon(Icons.code, color: kNavy),
            title: const Text('Open Source'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showOpenSourceDialog,
          ),

          const SizedBox(height: 32),
        ],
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
          color: kTeal,
        ),
      ),
    );
  }
}
