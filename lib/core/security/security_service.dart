import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../db/database_provider.dart';

final securityServiceProvider = Provider<SecurityService>((ref) {
  return SecurityService(
    ref.watch(secureStorageProvider),
    LocalAuthentication(),
  );
});

final pinEnabledProvider = FutureProvider<bool>((ref) {
  return ref.watch(securityServiceProvider).isPinEnabled();
});

class SecurityService {
  SecurityService(this._storage, this._localAuth);

  static const _pinHashKey = 'state_log.pin.hash';
  static const _pinSaltKey = 'state_log.pin.salt';
  static const _biometricEnabledKey = 'state_log.biometric.enabled';

  final FlutterSecureStorage _storage;
  final LocalAuthentication _localAuth;

  Future<bool> isPinEnabled() async {
    final hash = await _storage.read(key: _pinHashKey);
    return hash != null && hash.isNotEmpty;
  }

  Future<void> setPin(String pin) async {
    final salt = _randomSalt();
    await _storage.write(key: _pinSaltKey, value: salt);
    await _storage.write(key: _pinHashKey, value: _hashPin(pin, salt));
  }

  Future<void> clearPin() async {
    await _storage.delete(key: _pinHashKey);
    await _storage.delete(key: _pinSaltKey);
    await _storage.delete(key: _biometricEnabledKey);
  }

  Future<bool> verifyPin(String pin) async {
    final salt = await _storage.read(key: _pinSaltKey);
    final hash = await _storage.read(key: _pinHashKey);
    if (salt == null || hash == null) return true;
    return _hashPin(pin, salt) == hash;
  }

  Future<bool> canUseBiometrics() async {
    final canCheck = await _localAuth.canCheckBiometrics;
    final supported = await _localAuth.isDeviceSupported();
    return canCheck && supported;
  }

  Future<bool> isBiometricEnabled() async {
    return await _storage.read(key: _biometricEnabledKey) == 'true';
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await _storage.write(key: _biometricEnabledKey, value: enabled.toString());
  }

  Future<bool> unlockWithBiometrics() async {
    if (!await isBiometricEnabled()) return false;
    if (!await canUseBiometrics()) return false;

    return _localAuth.authenticate(
      localizedReason: 'Разблокировать StateLog',
      options: const AuthenticationOptions(
        biometricOnly: true,
        stickyAuth: true,
      ),
    );
  }

  String _randomSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64UrlEncode(bytes);
  }

  String _hashPin(String pin, String salt) {
    final bytes = utf8.encode('$salt:$pin');
    return sha256.convert(bytes).toString();
  }
}
