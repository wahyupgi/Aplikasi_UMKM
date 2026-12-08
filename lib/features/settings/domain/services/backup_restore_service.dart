import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart' as sqflite;

import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_schema.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/services/audit_log_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/id_generator.dart';
import '../../domain/entities/settings_entities.dart';

/// Layanan Backup & Restore Offline berbasis ZIP (`usahaflow.db`, media lokal,
/// dan `manifest.json`) beserta validasi integritas SQLite dan auto-backup pengaman.
class BackupRestoreService {
  BackupRestoreService({
    required this._appDatabase,
    required this._auditLogService,
  });

  final AppDatabase _appDatabase;
  final AuditLogService _auditLogService;

  static const String _manifestName = 'manifest.json';

  /// Membuat paket backup ZIP lengkap beserta WAL checkpoint & checksum SHA-256.
  Future<BackupResult> createBackupZip({
    Directory? targetDirectory,
    Directory? mediaRootDirectory,
    bool isAutoSafetyBackup = false,
  }) async {
    if (_appDatabase.isInMemory) {
      throw const BackupException(
        'Database in-memory tidak mendukung pembuatan file backup fisik.',
      );
    }

    await _appDatabase.checkpointWal();
    final dbPath = await _appDatabase.resolveDatabasePath();
    final dbFile = File(dbPath);
    if (!await dbFile.exists()) {
      throw const BackupException('File database lokal tidak ditemukan.');
    }

    final dbBytes = await dbFile.readAsBytes();
    final dbSha256 = sha256.convert(dbBytes).toString();
    final createdAtIso = DateFormatter.nowIsoUtc();

    final archive = Archive()
      ..addFile(
        ArchiveFile(AppConstants.databaseName, dbBytes.length, dbBytes),
      );

    var mediaCount = 0;
    try {
      final mediaRoot =
          mediaRootDirectory ?? await getApplicationDocumentsDirectory();
      final mediaDir = Directory(p.join(mediaRoot.path, 'media'));
      if (await mediaDir.exists()) {
        await for (final entity in mediaDir.list(recursive: true)) {
          if (entity is File) {
            final rel = p.posix.joinAll(<String>[
              'media',
              ...p.split(p.relative(entity.path, from: mediaDir.path)),
            ]);
            final bytes = await entity.readAsBytes();
            archive.addFile(ArchiveFile(rel, bytes.length, bytes));
            mediaCount++;
          }
        }
      }
    } catch (_) {
      // Abaikan jika direktori dokumen tidak tersedia pada environment test tanpa media.
    }

    final manifestMap = <String, Object?>{
      'app_name': AppConstants.appName,
      'app_version': AppConstants.appVersion,
      'schema_version': _appDatabase.version,
      'created_at': createdAtIso,
      'db_filename': AppConstants.databaseName,
      'db_sha256': dbSha256,
      'media_count': mediaCount,
    };
    final manifestBytes = utf8.encode(jsonEncode(manifestMap));
    archive.addFile(
      ArchiveFile(_manifestName, manifestBytes.length, manifestBytes),
    );

    final encodedZip = ZipEncoder().encode(archive);
    if (encodedZip == null) {
      throw const BackupException('Gagal mengompresi file backup ZIP.');
    }

    final outRoot = targetDirectory ?? await getApplicationDocumentsDirectory();
    final backupDir = Directory(p.join(outRoot.path, 'backups'));
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }

    final stamp = _fileTimestamp(DateTime.now());
    final prefix = isAutoSafetyBackup
        ? 'pre_restore_safety'
        : 'usahaflow_backup';
    final outFile = File(p.join(backupDir.path, '${prefix}_$stamp.zip'));
    await outFile.writeAsBytes(encodedZip, flush: true);

    if (!isAutoSafetyBackup) {
      await _appDatabase.setSetting(
        SettingKeys.lastBackupAt,
        createdAtIso,
        updatedAtIso: createdAtIso,
      );
      await _auditLogService.log(
        action: 'BACKUP_CREATED',
        entityType: 'BACKUP',
        summary: 'Backup ZIP dibuat (${outFile.path})',
      );
    }

    return BackupResult(
      file: outFile,
      createdAtIso: createdAtIso,
      dbSizeBytes: dbBytes.length,
      mediaCount: mediaCount,
      sha256: dbSha256,
    );
  }

  /// Memvalidasi ZIP backup (manifest, path safety, checksum SHA-256, 21 tabel,
  /// dan `PRAGMA integrity_check`) pada salinan temporer tanpa menyentuh DB aktif.
  Future<BackupValidationResult> validateBackupZip(File zipFile) async {
    if (!await zipFile.exists()) {
      throw const BackupException('File backup tidak ditemukan.');
    }

    final Archive archive;
    try {
      final zipBytes = await zipFile.readAsBytes();
      archive = ZipDecoder().decodeBytes(zipBytes);
    } catch (e) {
      throw BackupException(
        'File bukan arsip ZIP backup yang valid atau rusak.',
        cause: e,
      );
    }

    ArchiveFile? manifestEntry;
    ArchiveFile? dbEntry;
    var mediaCount = 0;

    for (final entry in archive) {
      if (!entry.isFile) continue;
      final name = entry.name;
      if (_hasUnsafePath(name)) {
        throw const BackupException(
          'Arsip backup mengandung jalur file yang tidak aman.',
        );
      }
      if (name == _manifestName) {
        manifestEntry = entry;
      } else if (name == AppConstants.databaseName) {
        dbEntry = entry;
      } else if (name.startsWith('media/')) {
        mediaCount++;
      }
    }

    if (manifestEntry == null || dbEntry == null) {
      throw const BackupException(
        'Arsip backup tidak lengkap (manifest.json atau database tidak ditemukan).',
      );
    }

    final Map<String, Object?> manifest;
    try {
      final rawJson = utf8.decode(manifestEntry.content as List<int>);
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, Object?>) {
        throw const FormatException('Format manifest tidak sesuai');
      }
      manifest = decoded;
    } catch (e) {
      throw BackupException('File manifest.json tidak valid.', cause: e);
    }

    if (manifest['app_name'] != AppConstants.appName) {
      throw const BackupException(
        'File backup ini bukan berasal dari aplikasi UsahaFlow.',
      );
    }

    final schemaVersion = (manifest['schema_version'] as num?)?.toInt() ?? 0;
    if (schemaVersion < 1 || schemaVersion > _appDatabase.version) {
      throw BackupException(
        'Versi skema backup (v$schemaVersion) tidak kompatibel dengan versi aplikasi (v${_appDatabase.version}).',
      );
    }

    final dbBytes = dbEntry.content as List<int>;
    if (dbBytes.isEmpty) {
      throw const BackupException('File database di dalam backup kosong.');
    }

    final expectedSha = manifest['db_sha256'] as String?;
    if (expectedSha != null && expectedSha.isNotEmpty) {
      final actualSha = sha256.convert(dbBytes).toString();
      if (actualSha != expectedSha) {
        throw const BackupException(
          'Checksum database tidak cocok. File backup kemungkinan korup atau telah diubah.',
        );
      }
    }

    final tempDir = await Directory.systemTemp.createTemp('uf_validate_');
    final tempDbFile = File(p.join(tempDir.path, 'validate.db'));
    sqflite.Database? tempDb;
    try {
      await tempDbFile.writeAsBytes(dbBytes, flush: true);
      tempDb = await _appDatabase.databaseFactory.openDatabase(
        tempDbFile.path,
        options: sqflite.OpenDatabaseOptions(
          readOnly: true,
          singleInstance: false,
        ),
      );
      final integrityRows = await tempDb.rawQuery('PRAGMA integrity_check;');
      final integrityOk =
          integrityRows.isNotEmpty &&
          integrityRows.first.values.first?.toString().toLowerCase() == 'ok';
      if (!integrityOk) {
        throw const BackupException(
          'Pemeriksaan integritas SQLite pada file backup gagal.',
        );
      }

      final tables = await tempDb.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%';",
      );
      final tableSet = tables
          .map((r) => r['name'] as String?)
          .whereType<String>()
          .toSet();
      for (final requiredTable in DatabaseTables.allTables) {
        if (!tableSet.contains(requiredTable)) {
          throw BackupException(
            'Struktur database backup tidak lengkap (tabel "$requiredTable" hilang).',
          );
        }
      }
    } on BackupException {
      rethrow;
    } catch (e) {
      throw BackupException(
        'Gagal membuka atau memverifikasi database backup.',
        cause: e,
      );
    } finally {
      await tempDb?.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }

    return BackupValidationResult(
      appVersion: (manifest['app_version'] as String?) ?? '1.0.0',
      schemaVersion: schemaVersion,
      createdAtIso: (manifest['created_at'] as String?) ?? '-',
      mediaCount: mediaCount,
      dbSizeBytes: dbBytes.length,
    );
  }

  /// Memulihkan database dan media lokal dari file backup ZIP dengan
  /// otomatis membuat backup pengaman terlebih dahulu sebelum menimpa DB aktif.
  Future<RestoreResult> restoreFromBackupZip(
    File zipFile, {
    Directory? safetyBackupDirectory,
    Directory? mediaRootDirectory,
  }) async {
    final validation = await validateBackupZip(zipFile);

    final safetyBackup = await createBackupZip(
      targetDirectory: safetyBackupDirectory,
      mediaRootDirectory: mediaRootDirectory,
      isAutoSafetyBackup: true,
    );

    final zipBytes = await zipFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(zipBytes);
    final dbEntry = archive.firstWhere(
      (e) => e.isFile && e.name == AppConstants.databaseName,
    );
    final newDbBytes = dbEntry.content as List<int>;

    final activeDbPath = await _appDatabase.resolveDatabasePath();
    final activeDbFile = File(activeDbPath);
    final prevDbBackupBytes = await activeDbFile.exists()
        ? await activeDbFile.readAsBytes()
        : null;

    await _appDatabase.close();

    var mediaRestoredCount = 0;
    try {
      await _deleteSidecarFiles(activeDbPath);
      await activeDbFile.writeAsBytes(newDbBytes, flush: true);

      final isHealthy = await _appDatabase.checkIntegrity();
      if (!isHealthy) {
        throw const BackupException(
          'Database hasil pemulihan tidak lolos uji integritas.',
        );
      }

      final mediaRoot =
          mediaRootDirectory ?? await getApplicationDocumentsDirectory();
      final mediaDir = Directory(p.join(mediaRoot.path, 'media'));
      if (await mediaDir.exists()) {
        await mediaDir.delete(recursive: true);
      }

      for (final entry in archive) {
        if (!entry.isFile || !entry.name.startsWith('media/')) continue;
        final parts = p.posix.split(entry.name);
        if (parts.length < 2 ||
            parts.any((seg) => seg == '..' || seg.isEmpty)) {
          continue;
        }
        final targetPath = p.joinAll(<String>[mediaRoot.path, ...parts]);
        final outFile = File(targetPath);
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(entry.content as List<int>, flush: true);
        mediaRestoredCount++;
      }

      await _auditLogService.log(
        action: 'BACKUP_RESTORED',
        entityType: 'BACKUP',
        summary:
            'Data dipulihkan dari backup (skema v${validation.schemaVersion}, $mediaRestoredCount file media)',
      );
    } catch (e) {
      if (prevDbBackupBytes != null) {
        await _appDatabase.close();
        await _deleteSidecarFiles(activeDbPath);
        await activeDbFile.writeAsBytes(prevDbBackupBytes, flush: true);
        await _appDatabase.database;
      }
      if (e is BackupException) rethrow;
      throw BackupException('Gagal memulihkan data backup: $e', cause: e);
    }

    return RestoreResult(
      safetyBackupFile: safetyBackup.file,
      restoredSchemaVersion: validation.schemaVersion,
      mediaRestoredCount: mediaRestoredCount,
    );
  }

  Future<void> shareBackupFile(File file) async {
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(file.path)],
        text: 'Cadangan data lokal UsahaFlow',
      ),
    );
  }

  static Future<void> _deleteSidecarFiles(String dbPath) async {
    for (final suffix in const <String>['-wal', '-shm', '-journal']) {
      final f = File('$dbPath$suffix');
      if (await f.exists()) {
        await f.delete();
      }
    }
  }

  static bool _hasUnsafePath(String entryName) {
    if (entryName.startsWith('/') || entryName.startsWith('\\')) return true;
    final parts = entryName.split(RegExp(r'[/\\]'));
    return parts.contains('..');
  }

  static String _fileTimestamp(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    final suffix = IdGenerator.newUuid().substring(0, 4);
    return '${dt.year}${two(dt.month)}${two(dt.day)}_${two(dt.hour)}${two(dt.minute)}${two(dt.second)}_$suffix';
  }
}
