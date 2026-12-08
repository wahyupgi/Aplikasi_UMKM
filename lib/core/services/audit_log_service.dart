import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import '../database/database_schema.dart';
import '../utils/date_formatter.dart';
import '../utils/id_generator.dart';

/// Layanan pencatatan audit aktivitas penting secara lokal tanpa data sensitif.
class AuditLogService {
  const AuditLogService(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<void> log({
    required String action,
    required String entityType,
    String? entityId,
    required String summary,
    Map<String, Object?>? metadata,
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await _appDatabase.database;
    await db.insert(DatabaseTables.auditLogs, <String, Object?>{
      'id': IdGenerator.newUuid(),
      'action': action,
      'entity_type': entityType,
      'entity_id': entityId,
      'summary': summary,
      'metadata_json': metadata == null ? null : jsonEncode(metadata),
      'created_at': DateFormatter.nowIsoUtc(),
    });
  }
}
