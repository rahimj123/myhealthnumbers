import 'dart:io';

import 'package:sqflite_sqlcipher/sqflite.dart' as sqlcipher;
import 'package:path/path.dart';
import '../constants/paths.dart';

class DatabaseService {
  sqlcipher.Database? _database;

  Future<sqlcipher.Database> openDatabase({required String password}) async {
    if (_database != null) return _database!;

    final path = await sqlcipher.getDatabasesPath();
    final dbPath = join(path, Paths.databaseFile);
    try {
      _database = await _openSqlCipherDatabase(dbPath, password);
    } catch (_) {
      _database = await _recoverAndOpenDatabase(dbPath, password);
    }
    return _database!;
  }

  Future<sqlcipher.Database> _openSqlCipherDatabase(
    String dbPath,
    String password,
  ) {
    return sqlcipher.openDatabase(
      dbPath,
      password: password,
      version: 4,
      onCreate: (db, version) async {
        await _createSettingsTable(db);
        await _createReadingsTable(db);   // includes report_id + lab_name (v4)
        await _createReportsTable(db);
        await _createCalculatedReadingsTable(db);
        await _createBiomarkersTable(db);
        await _createRemindersTable(db);
        await _createExtractionJobsTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createReadingsTable(db);
        }
        if (oldVersion < 3) {
          await _ensureReadingReviewColumns(db);
          await _createReportsTable(db);
          await _createCalculatedReadingsTable(db);
          await _createBiomarkersTable(db);
          await _createRemindersTable(db);
          await _createExtractionJobsTable(db);
        }
        if (oldVersion < 4) {
          // Add report linkage columns so each reading can be traced back
          // to the source report — enables longitudinal "progress over time" view.
          await _ensureReadingReportColumns(db);
        }
      },
    );
  }

  Future<sqlcipher.Database> _recoverAndOpenDatabase(
    String dbPath,
    String password,
  ) async {
    final dbFile = File(dbPath);
    if (!await dbFile.exists()) {
      return _openSqlCipherDatabase(dbPath, password);
    }

    final backupPath =
        '$dbPath.unopenable.${DateTime.now().millisecondsSinceEpoch}.bak';
    await dbFile.rename(backupPath);

    final walFile = File('$dbPath-wal');
    if (await walFile.exists()) {
      await walFile.rename('$backupPath-wal');
    }
    final shmFile = File('$dbPath-shm');
    if (await shmFile.exists()) {
      await shmFile.rename('$backupPath-shm');
    }

    return _openSqlCipherDatabase(dbPath, password);
  }

  Future<void> _createSettingsTable(sqlcipher.Database db) async {
    await db.execute('CREATE TABLE IF NOT EXISTS settings(key TEXT PRIMARY KEY, value TEXT)');
  }

  Future<void> _createReadingsTable(sqlcipher.Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS readings(
        id TEXT PRIMARY KEY,
        label TEXT NOT NULL,
        canonical_name TEXT NOT NULL,
        value REAL NOT NULL,
        unit TEXT NOT NULL,
        recorded_at TEXT NOT NULL,
        status TEXT NOT NULL,
        confirmed_by_user INTEGER DEFAULT 0,
        review_reason TEXT,
        report_id TEXT,
        lab_name TEXT
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_readings_recorded_at ON readings(recorded_at DESC)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_readings_canonical ON readings(canonical_name)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_readings_report ON readings(report_id)');
  }

  Future<void> _ensureReadingReviewColumns(sqlcipher.Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(readings)');
    final names = columns.map((column) => column['name']).toSet();
    if (!names.contains('confirmed_by_user')) {
      await db.execute('ALTER TABLE readings ADD COLUMN confirmed_by_user INTEGER DEFAULT 0');
    }
    if (!names.contains('review_reason')) {
      await db.execute('ALTER TABLE readings ADD COLUMN review_reason TEXT');
    }
  }

  /// v4 migration: add report linkage columns to existing readings table.
  Future<void> _ensureReadingReportColumns(sqlcipher.Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(readings)');
    final names = columns.map((column) => column['name']).toSet();
    if (!names.contains('report_id')) {
      await db.execute('ALTER TABLE readings ADD COLUMN report_id TEXT');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_readings_report ON readings(report_id)');
    }
    if (!names.contains('lab_name')) {
      await db.execute('ALTER TABLE readings ADD COLUMN lab_name TEXT');
    }
    if (!names.contains('canonical_name') || true) {
      // Add canonical_name index if not already present (safe to run multiple times)
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_readings_canonical ON readings(canonical_name)');
    }
  }

  Future<void> _createReportsTable(sqlcipher.Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS reports(
        id TEXT PRIMARY KEY,
        lab_name TEXT,
        report_date TEXT,
        test_date TEXT,
        source_path TEXT,
        ocr_provider TEXT,
        created_at TEXT
      )
    ''');
  }

  Future<void> _createCalculatedReadingsTable(sqlcipher.Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS calculated_readings(
        id TEXT PRIMARY KEY,
        formula_name TEXT,
        input_reading_ids TEXT,
        result_value REAL,
        result_unit TEXT,
        calculated_at TEXT,
        user_override INTEGER DEFAULT 0,
        override_reason TEXT
      )
    ''');
  }

  Future<void> _createBiomarkersTable(sqlcipher.Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS biomarkers(
        id TEXT PRIMARY KEY,
        canonical_name TEXT,
        synonyms TEXT,
        default_unit TEXT,
        reference_range_low REAL,
        reference_range_high REAL,
        category TEXT
      )
    ''');
  }

  Future<void> _createRemindersTable(sqlcipher.Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS reminders(
        id TEXT PRIMARY KEY,
        biomarker_id TEXT,
        interval_days INTEGER,
        next_due TEXT,
        enabled INTEGER DEFAULT 1
      )
    ''');
  }

  Future<void> _createExtractionJobsTable(sqlcipher.Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS extraction_jobs(
        id TEXT PRIMARY KEY,
        report_id TEXT,
        provider_name TEXT,
        status TEXT,
        input_type TEXT,
        confidence_score REAL,
        raw_text_path TEXT,
        structured_json_path TEXT,
        created_at TEXT,
        completed_at TEXT,
        error_message TEXT
      )
    ''');
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
