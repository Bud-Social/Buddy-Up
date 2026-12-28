import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Biometric / device-credential app-lock. When enabled, the local auth
/// prompt gates access to the app (and therefore the tokens in secure
/// storage) on cold start and after the configured background timeout.
///
/// The server never sees biometrics — this is a device-local control only.
///
/// [allowDeviceCredential] decides whether a phone PIN/pattern/password may
/// stand in for biometrics (devices without enrolled biometrics, or a
/// finger that won't read). [lockTimeoutSeconds] is how long the app may
/// sit backgrounded before it relocks (0 = immediately).
class BiometricState {
  final bool enabled;
  final bool locked;
  final bool available; // device supports biometrics and/or a secure lock
  final bool hasBiometrics;
  final bool allowDeviceCredential;
  final int lockTimeoutSeconds;

  const BiometricState({
    this.enabled = false,
    this.locked = false,
    this.available = false,
    this.hasBiometrics = false,
    this.allowDeviceCredential = true,
    this.lockTimeoutSeconds = 0,
  });

  BiometricState copyWith({
    bool? enabled,
    bool? locked,
    bool? available,
    bool? hasBiometrics,
    bool? allowDeviceCredential,
    int? lockTimeoutSeconds,
  }) => BiometricState(
    enabled: enabled ?? this.enabled,
    locked: locked ?? this.locked,
    available: available ?? this.available,
    hasBiometrics: hasBiometrics ?? this.hasBiometrics,
    allowDeviceCredential: allowDeviceCredential ?? this.allowDeviceCredential,
    lockTimeoutSeconds: lockTimeoutSeconds ?? this.lockTimeoutSeconds,
  );
}

/// Whether returning to the foreground should relock, given how long the
/// app was backgrounded. Pure so the policy is unit-testable.
bool shouldRelockOnResume({
  required bool enabled,
  required bool locked,
  required Duration? backgroundedFor,
  required int lockTimeoutSeconds,
}) {
  if (!enabled || locked) return locked;
  if (lockTimeoutSeconds <= 0) return true;
  if (backgroundedFor == null) return true;
  return backgroundedFor.inSeconds >= lockTimeoutSeconds;
}

class BiometricController extends Notifier<BiometricState> {
  static const _prefKey = 'biometric_lock_enabled';
  static const _credPrefKey = 'biometric_lock_allow_credential';
  static const _timeoutPrefKey = 'biometric_lock_timeout_seconds';
  final LocalAuthentication _auth = LocalAuthentication();

  DateTime? _backgroundedAt;

  @override
  BiometricState build() {
    _init();
    return const BiometricState();
  }

  Future<void> _init() async {
    final canCheck =
        await _auth.canCheckBiometrics || await _auth.isDeviceSupported();
    var hasBiometrics = false;
    try {
      hasBiometrics = (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      hasBiometrics = false;
    }
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_prefKey) ?? false;
    state = state.copyWith(
      available: canCheck,
      hasBiometrics: hasBiometrics,
      enabled: enabled && canCheck,
      // Lock immediately when the feature is on; unlocked per app session.
      locked: enabled && canCheck,
      allowDeviceCredential: prefs.getBool(_credPrefKey) ?? true,
      lockTimeoutSeconds: prefs.getInt(_timeoutPrefKey) ?? 0,
    );
  }

  Future<bool> setEnabled(bool on) async {
    if (on) {
      // Don't block enabling on an immediate auth prompt (can fail on some
      // devices/configs). The lock will be enforced on next resume/start.
      if (!state.available) return false;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, on);
    state = state.copyWith(enabled: on, locked: false);
    return true;
  }

  Future<void> setAllowDeviceCredential(bool allow) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_credPrefKey, allow);
    state = state.copyWith(allowDeviceCredential: allow);
  }

  Future<void> setLockTimeoutSeconds(int seconds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_timeoutPrefKey, seconds);
    state = state.copyWith(lockTimeoutSeconds: seconds);
  }

  /// Returns true when the user passed the local check.
  Future<bool> unlock() async {
    if (!state.enabled) return true;
    if (!state.locked) return true;
    final ok = await _authenticate('Unlock BuddyUp Fit');
    if (ok) {
      state = state.copyWith(locked: false);
    }
    return ok;
  }

  Future<void> relock() async {
    if (state.enabled) {
      state = state.copyWith(locked: true);
    }
  }

  /// App went to background: start the relock clock.
  void onAppPaused() {
    _backgroundedAt = DateTime.now();
  }

  /// App returned to foreground: relock if the timeout elapsed.
  void onAppResumed() {
    if (!state.enabled || state.locked) return;
    final backgroundedFor = _backgroundedAt == null
        ? null
        : DateTime.now().difference(_backgroundedAt!);
    _backgroundedAt = null;
    if (shouldRelockOnResume(
      enabled: state.enabled,
      locked: state.locked,
      backgroundedFor: backgroundedFor,
      lockTimeoutSeconds: state.lockTimeoutSeconds,
    )) {
      state = state.copyWith(locked: true);
    }
  }

  Future<bool> _authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        // Biometrics-only only when the user opted out of the device
        // credential AND the device actually has biometrics to offer.
        biometricOnly: state.hasBiometrics && !state.allowDeviceCredential,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }
}

final biometricProvider = NotifierProvider<BiometricController, BiometricState>(
  BiometricController.new,
);
