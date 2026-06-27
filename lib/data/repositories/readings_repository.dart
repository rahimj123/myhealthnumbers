import 'dart:async';
import 'package:sqflite_sqlcipher/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../core/database/database_service.dart';
import '../../core/security/local_security_service.dart';
import '../../shared/models/reading.dart';

class ReadingsRepository {
  final List<Reading> _items = [];
  final _controller = StreamController<List<Reading>>.broadcast();
  final _uuid = const Uuid();
  final DatabaseService _databaseService;
  final LocalSecurityService _securityService;

  ReadingsRepository({
    required DatabaseService databaseService,
    required LocalSecurityService securityService,
  })  : _databaseService = databaseService,
        _securityService = securityService {
    _load();
  }

  Stream<List<Reading>> watchAll() {
    if (!_controller.hasListener) {
      _controller.add(getAll());
    }
    return _controller.stream;
  }

  List<Reading> getAll() => List.unmodifiable(_items);

  Future<void> _load() async {
    final db = await _openDatabase();
    final rows = await db.query(
      'readings',
      orderBy: 'recorded_at DESC',
    );
    _items
      ..clear()
      ..addAll(rows.map(Reading.fromMap));
    _controller.add(getAll());
  }

  Future<void> addReading(Reading reading) async {
    final db = await _openDatabase();
    await db.insert(
      'readings',
      reading.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _items.insert(0, reading);
    _items.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    _controller.add(getAll());
  }

  Future<Reading> createFromParsed({
    required String label,
    required String canonicalName,
    required double value,
    required String unit,
    required DateTime recordedAt,
    required status,
    /// ID of the source report (links to reports table).
    /// Pass this whenever the reading was extracted from a scanned document
    /// so the Trends screen can group readings by report date.
    String? reportId,
    /// Human-readable lab name shown in Trends tooltips ("AKUH Karachi").
    String? labName,
  }) async {
    final r = Reading(
      id: _uuid.v4(),
      label: label,
      canonicalName: canonicalName,
      value: value,
      unit: unit,
      recordedAt: recordedAt,
      status: status,
      reportId: reportId,
      labName: labName,
    );
    await addReading(r);
    return r;
  }

  /// Returns all readings for a specific [canonicalName], ordered oldest→newest.
  /// Used by the Trends screen to build the timeline chart for a biomarker.
  List<Reading> getForBiomarker(String canonicalName) {
    return _items
        .where((r) => r.canonicalName == canonicalName)
        .toList()
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
  }

  /// Returns all distinct canonical names that have at least one reading.
  /// Used to populate the biomarker picker in the Trends screen.
  List<String> getTrackedBiomarkers() {
    return _items.map((r) => r.canonicalName).toSet().toList()..sort();
  }

  Future<void> deleteReading(String id) async {
    final db = await _openDatabase();
    await db.delete('readings', where: 'id = ?', whereArgs: [id]);
    _items.removeWhere((r) => r.id == id);
    _controller.add(getAll());
  }

  Future<Database> _openDatabase() async {
    final password = await _securityService.databasePassword();
    return _databaseService.openDatabase(password: password);
  }

  void dispose() {
    _controller.close();
  }
}
