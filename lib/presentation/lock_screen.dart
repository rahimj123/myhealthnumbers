import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/security/app_lock.dart';

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final TextEditingController _pinController = TextEditingController();
  String _message = '';
  bool _biometricAvailable = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepareBiometricUnlock());
  }

  Future<void> _prepareBiometricUnlock() async {
    final available = await ref.read(appLockProvider.notifier).canUseBiometrics();
    if (!mounted) return;
    setState(() => _biometricAvailable = available);
    if (available) {
      await _unlockWithBiometrics();
    }
  }

  Future<void> _unlock() async {
    final controller = ref.read(appLockProvider.notifier);
    final ok = await controller.unlockWithPin(_pinController.text);
    if (!ok) {
      setState(() => _message = 'Invalid PIN');
    }
  }

  Future<void> _unlockWithBiometrics() async {
    final controller = ref.read(appLockProvider.notifier);
    final ok = await controller.unlockWithBiometrics();
    if (!ok && mounted) {
      setState(() => _message = 'Biometric unlock was not available');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('App Locked', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              TextField(
                controller: _pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Enter PIN'),
              ),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _unlock, child: const Text('Unlock')),
              if (_biometricAvailable) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _unlockWithBiometrics,
                  child: const Text('Use biometrics'),
                ),
              ],
              const SizedBox(height: 8),
              Text(_message, style: const TextStyle(color: Colors.red)),
            ],
          ),
        ),
      ),
    );
  }
}
