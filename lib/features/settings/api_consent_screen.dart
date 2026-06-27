import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../presentation/theme.dart';
import '../../core/services/openmed_api_service.dart';

/// Shown the first time the user taps "Enhance with OpenMed AI".
/// Must be explicitly accepted before any API call is made.
class ApiConsentScreen extends StatefulWidget {
  /// Called when the user accepts consent and saves an API key.
  final VoidCallback? onConsentGranted;

  const ApiConsentScreen({super.key, this.onConsentGranted});

  @override
  State<ApiConsentScreen> createState() => _ApiConsentScreenState();
}

class _ApiConsentScreenState extends State<ApiConsentScreen> {
  final _keyController = TextEditingController();
  final _service = OpenMedApiService();

  bool _accepted = false;
  bool _saving = false;
  bool _obscureKey = true;

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _saveConsent() async {
    final key = _keyController.text.trim();
    if (key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your OpenMed PK API key')),
      );
      return;
    }
    setState(() => _saving = true);
    await _service.grantConsent(apiKey: key);
    if (!mounted) return;
    setState(() => _saving = false);
    widget.onConsentGranted?.call();
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('OpenMed AI — Data Consent'),
        leading: BackButton(onPressed: () => context.pop()),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              const SizedBox(height: 20),
              _buildWhatIsSentCard(),
              const SizedBox(height: 12),
              _buildNeverSentCard(),
              const SizedBox(height: 12),
              _buildHowItWorksCard(),
              const SizedBox(height: 20),
              _buildApiKeyField(),
              const SizedBox(height: 16),
              _buildConsentCheckbox(),
              const SizedBox(height: 20),
              _buildAcceptButton(),
              const SizedBox(height: 12),
              _buildRevokeLink(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: kPrimary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(Icons.biotech_outlined, color: kPrimary, size: 36),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'OpenMed PK Analysis',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: kNavy,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'AI-powered enrichment for Pakistani lab reports',
                      style: TextStyle(fontSize: 12, color: kNavy),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Before connecting to the OpenMed PK API, please review exactly what data will and will not leave your device.',
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey.shade700,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _buildWhatIsSentCard() {
    return _ConsentCard(
      title: 'What is sent to OpenMed PK',
      icon: Icons.upload_outlined,
      iconColor: kPrimary,
      items: const [
        _ConsentItem(
          icon: Icons.text_snippet_outlined,
          text: 'Extracted text from your blood test (OCR output only)',
          note: 'The photo itself is never transmitted — only the text ML Kit extracted from it',
        ),
        _ConsentItem(
          icon: Icons.person_outline,
          text: 'Optionally: your age and biological sex',
          note: 'Used only for reference range adjustment. Not linked to your identity.',
        ),
        _ConsentItem(
          icon: Icons.science_outlined,
          text: 'Lab provider name (e.g. "Chughtai") if detected',
          note: 'Helps apply correct Pakistani reference ranges',
        ),
      ],
    );
  }

  Widget _buildNeverSentCard() {
    return _ConsentCard(
      title: 'What is NEVER sent',
      icon: Icons.block_outlined,
      iconColor: kStatusRed,
      items: const [
        _ConsentItem(
          icon: Icons.person_off_outlined,
          text: 'Your name, CNIC, phone number, or email',
          note: 'Automatically stripped before any API call',
        ),
        _ConsentItem(
          icon: Icons.image_not_supported_outlined,
          text: 'Your photo or PDF',
          note: 'Google ML Kit runs entirely on-device — images stay on your phone',
        ),
        _ConsentItem(
          icon: Icons.location_off_outlined,
          text: 'Your location, device ID, or account information',
          note: 'The API is completely anonymous',
        ),
        _ConsentItem(
          icon: Icons.medical_services_outlined,
          text: 'Doctor name, hospital, or referring details',
          note: 'These are stripped from the OCR text before transmission',
        ),
      ],
    );
  }

  Widget _buildHowItWorksCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kNavy.withOpacity(0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kNavy.withOpacity(0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, color: kNavy.withOpacity(0.6), size: 16),
              const SizedBox(width: 8),
              Text(
                'How It Works',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: kNavy.withOpacity(0.8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Your app already analyses your report fully on-device. OpenMed PK adds a second-pass enrichment — improving interpretation of Pakistani lab naming conventions (CBP, KFTs, SGPT, BS Fasting) and providing population-specific reference ranges. You can use the app perfectly without enabling this.',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade700,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.lock_outline, color: kTeal, size: 14),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'API key stored in Android Keystore. All requests over TLS 1.3.',
                  style: TextStyle(
                    fontSize: 11,
                    color: kTeal.withOpacity(0.8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildApiKeyField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'OpenMed PK API Key',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: kNavy,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _keyController,
          obscureText: _obscureKey,
          style: const TextStyle(fontSize: 14, fontFamily: 'monospace'),
          decoration: InputDecoration(
            hintText: 'pk_live_xxxxxxxxxxxxxxxxxxxx',
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            suffixIcon: IconButton(
              icon: Icon(
                _obscureKey ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                color: Colors.grey.shade500,
              ),
              onPressed: () => setState(() => _obscureKey = !_obscureKey),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Contact PaysysLabs to obtain your API key: rahim.jindani@paysyslabs.com',
          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
        ),
      ],
    );
  }

  Widget _buildConsentCheckbox() {
    return GestureDetector(
      onTap: () => setState(() => _accepted = !_accepted),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: _accepted,
            activeColor: kPrimary,
            onChanged: (v) => setState(() => _accepted = v ?? false),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'I understand that only anonymized OCR text will be sent. I confirm no identifiable information will be transmitted, and I consent to this data being processed by PaysysLabs Pakistan for report enrichment.',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade700, height: 1.4),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAcceptButton() {
    return ElevatedButton.icon(
      onPressed: (_accepted && !_saving) ? _saveConsent : null,
      icon: _saving
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.white),
            )
          : const Icon(Icons.check_circle_outline),
      label: Text(_saving ? 'Saving...' : 'Enable OpenMed AI Analysis'),
      style: ElevatedButton.styleFrom(
        backgroundColor: kPrimary,
        disabledBackgroundColor: Colors.grey.shade300,
        padding: const EdgeInsets.symmetric(vertical: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildRevokeLink() {
    return FutureBuilder<bool>(
      future: _service.hasUserConsent(),
      builder: (context, snapshot) {
        if (snapshot.data != true) return const SizedBox.shrink();
        return Center(
          child: TextButton.icon(
            onPressed: () async {
              await _service.revokeConsent();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('Consent revoked. API key deleted from device.')),
              );
              setState(() {});
            },
            icon: const Icon(Icons.delete_outline, color: kStatusRed, size: 16),
            label: const Text(
              'Revoke consent & delete API key',
              style: TextStyle(color: kStatusRed, fontSize: 13),
            ),
          ),
        );
      },
    );
  }
}

// ── Supporting widgets ─────────────────────────────────────────────────────────

class _ConsentCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color iconColor;
  final List<_ConsentItem> items;

  const _ConsentCard({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: iconColor, size: 18),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: iconColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...items.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(item.icon, size: 16, color: Colors.grey.shade500),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.text,
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w500),
                            ),
                            if (item.note != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                item.note!,
                                style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade500,
                                    height: 1.3),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }
}

class _ConsentItem {
  final IconData icon;
  final String text;
  final String? note;

  const _ConsentItem({required this.icon, required this.text, this.note});
}
