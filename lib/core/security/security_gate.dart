import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'security_service.dart';

class SecurityGate extends ConsumerStatefulWidget {
  const SecurityGate({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<SecurityGate> createState() => _SecurityGateState();
}

class _SecurityGateState extends ConsumerState<SecurityGate> {
  final _pinController = TextEditingController();
  bool _unlocked = false;
  String? _error;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pinEnabled = ref.watch(pinEnabledProvider);

    return pinEnabled.when(
      loading: () => const ColoredBox(
        color: Colors.transparent,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => widget.child,
      data: (enabled) {
        if (!enabled || _unlocked) return widget.child;
        return _LockScreen(
          pinController: _pinController,
          error: _error,
          onUnlock: _unlockWithPin,
          onBiometricUnlock: _unlockWithBiometrics,
        );
      },
    );
  }

  Future<void> _unlockWithPin() async {
    final ok = await ref
        .read(securityServiceProvider)
        .verifyPin(_pinController.text);
    if (!mounted) return;
    setState(() {
      _unlocked = ok;
      _error = ok ? null : 'PIN не подошёл';
    });
  }

  Future<void> _unlockWithBiometrics() async {
    final ok = await ref.read(securityServiceProvider).unlockWithBiometrics();
    if (!mounted) return;
    setState(() {
      _unlocked = ok;
      _error = ok ? null : 'Не удалось разблокировать';
    });
  }
}

class _LockScreen extends StatelessWidget {
  const _LockScreen({
    required this.pinController,
    required this.error,
    required this.onUnlock,
    required this.onBiometricUnlock,
  });

  final TextEditingController pinController;
  final String? error;
  final VoidCallback onUnlock;
  final VoidCallback onBiometricUnlock;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 40,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'StateLog заблокирован',
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: pinController,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 12,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: 'PIN',
                      errorText: error,
                      counterText: '',
                    ),
                    onSubmitted: (_) => onUnlock(),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: onUnlock,
                    icon: const Icon(Icons.lock_open),
                    label: const Text('Разблокировать'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: onBiometricUnlock,
                    icon: const Icon(Icons.fingerprint),
                    label: const Text('Биометрия'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
