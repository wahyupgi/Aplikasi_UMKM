import 'package:sqflite/sqflite.dart' hide DatabaseException;

import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_schema.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/services/audit_log_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/id_generator.dart';
import '../../domain/entities/payment_session_entity.dart';

/// Repository sesi pembayaran QRIS Simulasi (tidak pernah memproses QRIS asli).
class PaymentSessionRepository {
  PaymentSessionRepository({
    required this._appDatabase,
    required this._auditLogService,
  });

  final AppDatabase _appDatabase;
  final AuditLogService _auditLogService;

  static String buildDemoPayload({
    required String sessionId,
    required int amount,
    required String nonce,
  }) {
    return 'USAHAFLOW-DEMO|TXN:$sessionId|AMOUNT:$amount|NONCE:$nonce';
  }

  Future<PaymentSessionEntity> createSession({
    required int amount,
    DateTime? now,
  }) async {
    if (amount < 0) {
      throw const ValidationException('Nominal pembayaran tidak boleh negatif');
    }
    final db = await _appDatabase.database;
    return _insertSession(db, amount: amount, now: now);
  }

  Future<PaymentSessionEntity> regenerateSession({
    required String previousSessionId,
    required int amount,
    DateTime? now,
  }) async {
    if (amount < 0) {
      throw const ValidationException('Nominal pembayaran tidak boleh negatif');
    }
    return _appDatabase.runInTransaction((txn) async {
      final isoNow = DateFormatter.nowIsoUtc();
      await txn.update(
        DatabaseTables.paymentSessions,
        <String, Object?>{
          'status': AppConstants.statusCancelled,
          'updated_at': isoNow,
        },
        where: 'id = ? AND status = ?',
        whereArgs: <Object?>[previousSessionId, AppConstants.statusPending],
      );
      return _insertSession(txn, amount: amount, now: now);
    });
  }

  Future<void> cancelSession(String sessionId) async {
    final db = await _appDatabase.database;
    final isoNow = DateFormatter.nowIsoUtc();
    await db.update(
      DatabaseTables.paymentSessions,
      <String, Object?>{
        'status': AppConstants.statusCancelled,
        'updated_at': isoNow,
      },
      where: 'id = ? AND status = ?',
      whereArgs: <Object?>[sessionId, AppConstants.statusPending],
    );
    await _auditLogService.log(
      action: 'QRIS_SIMULATION_CANCELLED',
      entityType: 'PAYMENT_SESSION',
      entityId: sessionId,
      summary: 'Sesi QRIS simulasi dibatalkan',
    );
  }

  Future<PaymentSessionEntity?> getSessionById(String sessionId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseTables.paymentSessions,
      where: 'id = ?',
      whereArgs: <Object?>[sessionId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return PaymentSessionEntity.fromMap(rows.first);
  }

  Future<PaymentSessionEntity> _insertSession(
    DatabaseExecutor executor, {
    required int amount,
    DateTime? now,
  }) async {
    final current = now ?? DateTime.now();
    final isoNow = DateFormatter.nowIsoUtc();
    final id = IdGenerator.newUuid();
    final referenceCode = 'QR-${IdGenerator.newNonce(length: 8)}';
    final nonce = IdGenerator.newNonce(length: 12);
    final payload = buildDemoPayload(
      sessionId: id,
      amount: amount,
      nonce: nonce,
    );
    final expiresAt = current
        .add(const Duration(minutes: 15))
        .toUtc()
        .toIso8601String();

    final row = <String, Object?>{
      'id': id,
      'transaction_id': null,
      'reference_code': referenceCode,
      'nonce': nonce,
      'qr_payload': payload,
      'amount': amount,
      'status': AppConstants.statusPending,
      'is_simulation': 1,
      'expires_at': expiresAt,
      'created_at': isoNow,
      'updated_at': isoNow,
    };
    await executor.insert(DatabaseTables.paymentSessions, row);
    return PaymentSessionEntity.fromMap(row);
  }
}
