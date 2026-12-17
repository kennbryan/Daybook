import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class DraftDatabase {
  DraftDatabase._();
  static final DraftDatabase instance = DraftDatabase._();

  static const _dbName = 'daybook_local.db';
  static const _dbVersion = 1;
  static const tableCheckInDraft = 'check_in_drafts';

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, _dbName);
    _db = await openDatabase(
      path,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $tableCheckInDraft (
            date TEXT PRIMARY KEY,
            mood INTEGER,
            energy INTEGER,
            sleep_hours REAL NOT NULL DEFAULT 7.0,
            tags TEXT NOT NULL DEFAULT '[]',
            note TEXT NOT NULL DEFAULT '',
            updated_at TEXT NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  Future<void> saveDraft({
    required String date,
    int? mood,
    int? energy,
    double sleepHours = 7.0,
    Set<String> tags = const {},
    String note = '',
  }) async {
    final db = await database;
    await db.insert(
      tableCheckInDraft,
      {
        'date': date,
        'mood': mood,
        'energy': energy,
        'sleep_hours': sleepHours,
        'tags': jsonEncode(tags.toList()),
        'note': note,
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, dynamic>?> getDraft(String date) async {
    final db = await database;
    final rows = await db.query(
      tableCheckInDraft,
      where: 'date = ?',
      whereArgs: [date],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    final rawTags = row['tags'] as String? ?? '[]';
    final decodedTags = (jsonDecode(rawTags) as List<dynamic>)
        .map((e) => e.toString())
        .toSet();
    return {
      'date': row['date'] as String,
      'mood': row['mood'] as int?,
      'energy': row['energy'] as int?,
      'sleepHours': (row['sleep_hours'] as num?)?.toDouble() ?? 7.0,
      'tags': decodedTags,
      'note': row['note'] as String? ?? '',
    };
  }

  Future<void> deleteDraft(String date) async {
    final db = await database;
    await db.delete(
      tableCheckInDraft,
      where: 'date = ?',
      whereArgs: [date],
    );
  }
}

final draftDatabaseProvider = Provider<DraftDatabase>((ref) {
  return DraftDatabase.instance;
});