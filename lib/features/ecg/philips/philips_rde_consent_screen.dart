import 'package:flutter/material.dart';
import '../../../presentation/theme.dart';
import 'philips_rde_config.dart';

/// Opt-in consent and endpoint configuration screen for the Philips RDE module.
///
/// This screen must be shown and completed before any Philips SCP-ECG data
/// can be imported — either from a local file or from a hospital endpoint.
///
/// ### What the user consents to
/// - The app will read SCP-ECG binary files from their device or from a
///   configured hospital endpoint.
/// - The hospital endpoint URL and optional auth token will be stored
///   in the Android Keystore (not in plain SharedPreferences).
/// - No data is sent to Anthropic, PaysysLabs, or any third party.
/// - The user can revoke consent at any time from this screen.
///
/// ### Follows the same pattern as api_consent_screen.dart
class PhilipsRdeConsentScreen extends StatefulWidget {
  /// Called when the user successfully saves consent.
  final VoidCallback? onConsentGranted;

  const PhilipsRdeConsentScreen({super.key, this.onConsentGranted});

  @override
  State<PhilipsRdeConsentScreen> createState() =>
      _PhilipsRdeConsentScreenState();
}

class _PhilipsRdeConsentScreenState extends State<PhilipsRdeConsentScreen> {
  final _formKey          = GlobalKey<FormState>();
  final _hospitalCtrl     = TextEditingController();
  final _endpointCtrl     = TextEditingController();
  final _authTokenCtrl    = TextEditingController();
  final _configService    = PhilipsRdeConfigService();

  bool _consentChecked    = false;
  bool _localOnlyMode     = false;  // skip endpoint URL; allow local files only
  bool _showAuthToken     = false;  // toggle visibility
  bool _saving            = false;
  bool _hasExistingConfig = false;

  @override
  void initState() {
    super.initState();
    _loadExisting();
  }

  Future<void> _loadExisting() async {
    final config = await _configService.load();
    if (!mounted) return;
    if (config.consentGiven) {
      setState(() {
        _hasExistingConfig   = true;
        _hospitalCtrl.text   = config.hospitalName;
        _endpointCtrl.text   = config.endpointUrl ?? '';
        _localOnlyMode       = config.endpointUrl == null ||
                               config.endpointUrl!.isEmpty;
        _consentChecked      = true;
        // Auth token not pre-populated — user must re-enter to update
      });
    }
  }

  @override
  void dispose() {
    _hospitalCtrl.dispose();
    _endpointCtrl.dispose();
    _authTokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_consentChecked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please read and accept the terms above.'),
          backgroundColor: kStatusAmber,
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final config = PhilipsRdeConfig(
        hospitalName: _hospitalCtrl.text.trim(),
        endpointUrl:  _localOnlyMode
            ? null
            : _endpointCtrl.text.trim().isNotEmpty
                ? _endpointCtrl.text.trim()
                : null,
        authToken: _authTokenCtrl.text.trim().isNotEmpty
            ? _authTokenCtrl.text.trim()
            : null,
        consentGiven: true,
        consentDate:  DateTime.now().toUtc(),
      );
      await _configService.save(config);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Philips RDE integration enabled'),
          backgroundColor: kStatusGreen,
        ),
      );
      widget.onConsentGranted?.call();
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Save failed: $e'),
          backgroundColor: kStatusRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _revokeConsent() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Revoke Philips RDE Access'),
        content: const Text(
          'This will remove your hospital endpoint configuration and consent. '
          'You will no longer be able to import Philips SCP-ECG files until you '
          'set this up again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: kStatusRed),
            child: const Text('Revoke'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await _configService.clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Philips RDE access revoked')),
    );
    Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Philips RDE Setup'),
        leading: BackButton(onPressed: () => Navigator.of(context).pop()),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Banner ──────────────────────────────────────────────────────
              _InfoBanner(
                icon: Icons.monitor_heart_outlined,
                title: 'Philips SCP-ECG Import',
                body: 'This optional feature lets you import raw 12-lead ECG '
                    'waveform data directly from Philips cardiograph files '
                    '(.scp format). The data is read locally on your device. '
                    'If you have a Philips hospital endpoint, you can also '
                    'configure remote access below.',
              ),
              const SizedBox(height: 20),

              // ── What data is accessed ────────────────────────────────────────
              _SectionHeader('What this accesses'),
              const SizedBox(height: 10),
              _ConsentPoint(
                icon: Icons.description_outlined,
                text: 'SCP-ECG binary files (.scp) stored on your device or '
                    'exported from a Philips cardiograph system',
              ),
              _ConsentPoint(
                icon: Icons.lock_outline,
                text: 'Your hospital endpoint URL and auth token (if provided) '
                    'are stored exclusively in the Android Keystore — never in '
                    'plain storage or transmitted to third parties',
              ),
              _ConsentPoint(
                icon: Icons.cloud_off_outlined,
                text: 'No ECG waveform data is sent to PaysysLabs, Anthropic, '
                    'or any cloud service. All analysis runs on your device.',
              ),
              _ConsentPoint(
                icon: Icons.person_off_outlined,
                text: 'Patient identifiers from SCP files are displayed for '
                    'context only — they are never persisted or shared by this app.',
              ),
              const SizedBox(height: 20),

              // ── Hospital name ─────────────────────────────────────────────
              _SectionHeader('Your configuration'),
              const SizedBox(height: 10),
              TextFormField(
                controller: _hospitalCtrl,
                decoration: _fieldDecoration(
                  label: 'Hospital / institution name',
                  hint: 'e.g. Maroondah Hospital ED',
                  icon: Icons.local_hospital_outlined,
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Please enter a hospital name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // ── Local-only toggle ─────────────────────────────────────────
              SwitchListTile(
                value: _localOnlyMode,
                onChanged: (v) => setState(() => _localOnlyMode = v),
                title: const Text(
                  'Local files only (no network endpoint)',
                  style: TextStyle(fontSize: 14, color: kNavy),
                ),
                subtitle: const Text(
                  'Import .scp files you already have on your device',
                  style: TextStyle(fontSize: 12),
                ),
                activeColor: kPrimary,
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 12),

              // ── Network endpoint section ─────────────────────────────────
              if (!_localOnlyMode) ...[
                TextFormField(
                  controller: _endpointCtrl,
                  decoration: _fieldDecoration(
                    label: 'Philips RDE endpoint URL',
                    hint: 'https://rde.hospital.example.com/api/v1',
                    icon: Icons.link_outlined,
                  ),
                  keyboardType: TextInputType.url,
                  validator: (v) {
                    if (_localOnlyMode) return null;
                    if (v == null || v.trim().isEmpty) return null;
                    if (!v.trim().startsWith('https://')) {
                      return 'Only HTTPS endpoints are accepted';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _authTokenCtrl,
                  obscureText: !_showAuthToken,
                  decoration: _fieldDecoration(
                    label: 'Auth token (optional)',
                    hint: 'Bearer token or API key',
                    icon: Icons.vpn_key_outlined,
                    suffix: IconButton(
                      icon: Icon(
                        _showAuthToken
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 20,
                        color: Colors.grey,
                      ),
                      onPressed: () =>
                          setState(() => _showAuthToken = !_showAuthToken),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Contact your hospital IT or Philips support team for the '
                  'correct endpoint URL and authentication credentials.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 20),
              ],

              // ── Consent checkbox ──────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _consentChecked
                      ? kStatusGreen.withOpacity(0.07)
                      : kStatusAmber.withOpacity(0.07),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _consentChecked
                        ? kStatusGreen.withOpacity(0.4)
                        : kStatusAmber.withOpacity(0.4),
                  ),
                ),
                child: CheckboxListTile(
                  value: _consentChecked,
                  onChanged: (v) =>
                      setState(() => _consentChecked = v ?? false),
                  activeColor: kStatusGreen,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'I understand and consent to the above',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: kNavy,
                    ),
                  ),
                  subtitle: const Text(
                    'I can revoke this at any time from this screen.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // ── Save button ───────────────────────────────────────────────
              ElevatedButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: Text(_hasExistingConfig ? 'Update settings' : 'Enable Philips RDE'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: kNavy,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),

              // ── Revoke button (only shown if already configured) ───────────
              if (_hasExistingConfig) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _revokeConsent,
                  icon: const Icon(Icons.remove_circle_outline,
                      color: kStatusRed),
                  label: const Text('Revoke access',
                      style: TextStyle(color: kStatusRed)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: kStatusRed),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String label,
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      labelText:   label,
      hintText:    hint,
      prefixIcon:  Icon(icon, size: 20),
      suffixIcon:  suffix,
      filled:      true,
      fillColor:   Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
    );
  }
}

// ── Reusable sub-widgets ───────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: kNavy,
        letterSpacing: 0.8,
      ),
    );
  }
}

class _ConsentPoint extends StatelessWidget {
  final IconData icon;
  final String text;
  const _ConsentPoint({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: kPrimary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                  fontSize: 13, color: Colors.grey.shade700, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;

  const _InfoBanner({
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kPrimary.withOpacity(0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kPrimary.withOpacity(0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: kPrimary, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: kNavy)),
                const SizedBox(height: 4),
                Text(body,
                    style: TextStyle(
                        fontSize: 13,
                        color: kNavy.withOpacity(0.7),
                        height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
