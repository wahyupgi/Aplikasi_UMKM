import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/services/audit_log_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/validators.dart';
import '../../data/datasources/secure_key_value_store.dart';

enum PinVerifyStatus { success, invalidPin, lockedOut, notConfigured }

/// Hasil verifikasi PIN 6 digit beserta sisa percobaan atau sisa waktu kunci.
class PinVerifyResult {
  const PinVerifyResult({
    required this.status,
    this.remainingAttempts = 0,
    this.lockoutRemaining = Duration.zero,
  });

  final PinVerifyStatus status;
  final int remainingAttempts;
  final Duration lockoutRemaining;

  bool get isSuccess => status == PinVerifyStatus.success;
}

/// Layanan keamanan PIN 6 digit lokal:
/// - Menggunakan random salt 128-bit + key-stretched SHA-256 (10.000 iterasi).
/// - Tidak pernah menyimpan atau mencatat PIN dalam bentuk plaintext.
/// - Menerapkan pembatasan percobaan gagal dengan cooldown bertingkat.
class PinService {
  PinService({
    required this._secureStore,
    required this._appDatabase,
    required this._auditLogService,
  });

  static const String _keySalt = 'uf_pin_salt';
  static const String _keyHash = 'uf_pin_hash';
  static const String _keyFailedAttempts = 'uf_pin_failed_attempts';
  static const String _keyLockoutUntilMs = 'uf_pin_lockout_until_ms';
  static const String _keyLockoutLevel = 'uf_pin_lockout_level';

  static const int _hashIterations = 10000;
  static const List<int> _lockoutSecondsLevels = <int>[30, 60, 120];

  final SecureKeyValueStore _secureStore;
  final AppDatabase _appDatabase;
  final AuditLogService _auditLogService;
  final Random _secureRandom = Random.secure();

  Future<bool> isPinEnabled() async {
    final settingValue = await _appDatabase.getSetting(SettingKeys.pinEnabled);
    if (settingValue != 'true') return false;
    final hash = await _secureStore.read(_keyHash);
    final salt = await _secureStore.read(_keySalt);
    return hash != null && hash.isNotEmpty && salt != null && salt.isNotEmpty;
  }

  Future<Duration?> getRemainingLockout({DateTime? now}) async {
    final raw = await _secureStore.read(_keyLockoutUntilMs);
    if (raw == null) return null;
    final lockoutUntilMs = int.tryParse(raw);
    if (lockoutUntilMs == null) return null;

    final currentMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final diffMs = lockoutUntilMs - currentMs;
    if (diffMs <= 0) {
      await _secureStore.delete(_keyLockoutUntilMs);
      return null;
    }
    return Duration(milliseconds: diffMs);
  }

  Future<void> setNewPin(String pin) async {
    final error = Validators.sixDigitPin(pin);
    if (error != null) {
      throw ValidationException(error);
    }
    await _saveHashedPin(pin);
    await _resetAttempts();
    await _appDatabase.setSetting(
      SettingKeys.pinEnabled,
      'true',
      updatedAtIso: DateFormatter.nowIsoUtc(),
    );
    await _auditLogService.log(
      action: 'PIN_ENABLED',
      entityType: 'SECURITY',
      summary: 'PIN keamanan lokal 6 digit diaktifkan',
    );
  }

  Future<PinVerifyResult> verifyPin(String pin, {DateTime? now}) async {
    final currentNow = now ?? DateTime.now();
    final remainingLockout = await getRemainingLockout(now: currentNow);
    if (remainingLockout != null) {
      return PinVerifyResult(
        status: PinVerifyStatus.lockedOut,
        lockoutRemaining: remainingLockout,
      );
    }

    final salt = await _secureStore.read(_keySalt);
    final expectedHash = await _secureStore.read(_keyHash);
    if (salt == null || expectedHash == null) {
      return const PinVerifyResult(status: PinVerifyStatus.notConfigured);
    }

    final validationError = Validators.sixDigitPin(pin);
    final isMatch =
        validationError == null &&
        _constantTimeEquals(_computeHash(pin, salt), expectedHash);

    if (isMatch) {
      await _resetAttempts();
      return const PinVerifyResult(
        status: PinVerifyStatus.success,
        remainingAttempts: AppConstants.maxPinAttempts,
      );
    }

    final currentFailed =
        int.tryParse(await _secureStore.read(_keyFailedAttempts) ?? '') ?? 0;
    final nextFailed = currentFailed + 1;

    if (nextFailed >= AppConstants.maxPinAttempts) {
      final level =
          int.tryParse(await _secureStore.read(_keyLockoutLevel) ?? '') ?? 0;
      final clampedIndex = level.clamp(0, _lockoutSecondsLevels.length - 1);
      final lockoutDuration = Duration(
        seconds: _lockoutSecondsLevels[clampedIndex],
      );
      final lockoutUntil = currentNow.add(lockoutDuration);

      await _secureStore.write(
        _keyLockoutUntilMs,
        lockoutUntil.millisecondsSinceEpoch.toString(),
      );
      await _secureStore.write(_keyFailedAttempts, '0');
      await _secureStore.write(_keyLockoutLevel, '${level + 1}');
      await _auditLogService.log(
        action: 'PIN_LOCKED',
        entityType: 'SECURITY',
        summary: 'Percobaan PIN gagal berulang, kunci sementara aktif',
        metadata: <String, Object?>{'seconds': lockoutDuration.inSeconds},
      );

      return PinVerifyResult(
        status: PinVerifyStatus.lockedOut,
        lockoutRemaining: lockoutDuration,
      );
    }

    await _secureStore.write(_keyFailedAttempts, '$nextFailed');
    return PinVerifyResult(
      status: PinVerifyStatus.invalidPin,
      remainingAttempts: AppConstants.maxPinAttempts - nextFailed,
    );
  }

  Future<PinVerifyResult> changePin({
    required String currentPin,
    required String newPin,
    DateTime? now,
  }) async {
    final newError = Validators.sixDigitPin(newPin);
    if (newError != null) {
      throw ValidationException(newError);
    }

    final verification = await verifyPin(currentPin, now: now);
    if (!verification.isSuccess) {
      return verification;
    }

    await _saveHashedPin(newPin);
    await _auditLogService.log(
      action: 'PIN_CHANGED',
      entityType: 'SECURITY',
      summary: 'PIN keamanan lokal berhasil diubah',
    );
    return const PinVerifyResult(
      status: PinVerifyStatus.success,
      remainingAttempts: AppConstants.maxPinAttempts,
    );
  }

  Future<PinVerifyResult> disablePin({
    required String currentPin,
    DateTime? now,
  }) async {
    final verification = await verifyPin(currentPin, now: now);
    if (!verification.isSuccess) {
      return verification;
    }

    await _secureStore.delete(_keySalt);
    await _secureStore.delete(_keyHash);
    await _resetAttempts();
    await _appDatabase.setSetting(
      SettingKeys.pinEnabled,
      'false',
      updatedAtIso: DateFormatter.nowIsoUtc(),
    );
    await _auditLogService.log(
      action: 'PIN_DISABLED',
      entityType: 'SECURITY',
      summary: 'PIN keamanan lokal dinonaktifkan',
    );
    return const PinVerifyResult(
      status: PinVerifyStatus.success,
      remainingAttempts: AppConstants.maxPinAttempts,
    );
  }

  /// Menghapus seluruh kunci PIN dari penyimpanan aman (khusus Reset Data pabrik).
  Future<void> clearAllPinData() async {
    await _secureStore.delete(_keySalt);
    await _secureStore.delete(_keyHash);
    await _resetAttempts();
    await _appDatabase.setSetting(
      SettingKeys.pinEnabled,
      'false',
      updatedAtIso: DateFormatter.nowIsoUtc(),
    );
  }

  Future<void> _saveHashedPin(String pin) async {
    final saltBytes = List<int>.generate(16, (_) => _secureRandom.nextInt(256));
    final salt = base64UrlEncode(saltBytes);
    final hash = _computeHash(pin, salt);
    await _secureStore.write(_keySalt, salt);
    await _secureStore.write(_keyHash, hash);
  }

  Future<void> _resetAttempts() async {
    await _secureStore.delete(_keyFailedAttempts);
    await _secureStore.delete(_keyLockoutUntilMs);
    await _secureStore.delete(_keyLockoutLevel);
  }

  String _computeHash(String pin, String salt) {
    List<int> digestBytes = utf8.encode('$salt:$pin');
    for (var i = 0; i < _hashIterations; i++) {
      digestBytes = sha256.convert(digestBytes).bytes;
    }
    return base64UrlEncode(digestBytes);
  }

  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
