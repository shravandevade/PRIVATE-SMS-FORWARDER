import 'package:flutter/material.dart';
import '../../application/app_controller.dart';
import '../theme/app_theme.dart';

class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  final TextEditingController _pinController = TextEditingController();
  String? _error;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    if (widget.controller.settings.biometricEnabled &&
        widget.controller.state.permissions.biometricAvailable) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tryBiometric());
    }
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _tryBiometric() async {
    await widget.controller.authenticateBiometric();
  }

  Future<void> _verifyPin() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    final ok = await widget.controller.verifyPin(_pinController.text.trim());
    if (!mounted) return;
    setState(() {
      _checking = false;
      if (!ok) {
        _error = 'Incorrect PIN. Please try again.';
        _pinController.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final canBio = widget.controller.settings.biometricEnabled &&
        widget.controller.state.permissions.biometricAvailable;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.deepIndigo, AppColors.electricBlue],
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.lock_rounded, color: Colors.white, size: 30),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Private SMS Forwarder',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Enter your PIN to access forwarding rules and configuration.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _pinController,
                        keyboardType: TextInputType.number,
                        obscureText: true,
                        maxLength: 8,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 22, letterSpacing: 6, fontWeight: FontWeight.w700),
                        decoration: InputDecoration(
                          hintText: '••••',
                          counterText: '',
                          errorText: _error,
                        ),
                        onSubmitted: (_) => _verifyPin(),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _checking ? null : _verifyPin,
                          child: _checking
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Text('Unlock'),
                        ),
                      ),
                      if (canBio) ...[
                        const SizedBox(height: 10),
                        TextButton.icon(
                          onPressed: _tryBiometric,
                          icon: const Icon(Icons.fingerprint_rounded),
                          label: const Text('Use Biometrics'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
