import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

class AppDatabase {
  AppDatabase(this._secureStorage);

  static const schemaVersion = 1;
  static const _passphraseKey = 'state_log.db.passphrase';

  final FlutterSecureStorage _secureStorage;
  Database? _database;

  Future<Database> get instance async {
    final existing = _database;
    if (existing != null) return existing;

    final documents = await getApplicationDocumentsDirectory();
    final dbPath = p.join(documents.path, 'state_log.sqlite');
    final passphrase = await _getOrCreatePassphrase();

    final opened = await openDatabase(
      dbPath,
      password: passphrase,
      version: schemaVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _createSchema(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 1) {
          await _createSchema(db);
        }
      },
    );

    _database = opened;
    return opened;
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  Future<void> deleteAllData() async {
    final db = await instance;
    await db.transaction((txn) async {
      await txn.delete('entry_tags');
      await txn.delete('tags');
      await txn.delete('symptom_metrics');
      await txn.delete('events');
      await txn.delete('daily_entries');
    });
  }

  Future<String> _getOrCreatePassphrase() async {
    final saved = await _secureStorage.read(key: _passphraseKey);
    if (saved != null && saved.isNotEmpty) return saved;

    final random = Random.secure();
    final bytes = List<int>.generate(48, (_) => random.nextInt(256));
    final passphrase = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    await _secureStorage.write(key: _passphraseKey, value: passphrase);
    return passphrase;
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE daily_entries (
        id TEXT PRIMARY KEY,
        date TEXT NOT NULL UNIQUE,
        timezone TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        mood INTEGER NOT NULL,
        energy INTEGER NOT NULL,
        anxiety INTEGER NOT NULL,
        irritability INTEGER NOT NULL,
        stress INTEGER NOT NULL,
        sleep_hours REAL NOT NULL,
        sleep_quality INTEGER NOT NULL,
        social_load INTEGER NOT NULL,
        sensory_load INTEGER NOT NULL,
        productivity INTEGER NOT NULL,
        concentration INTEGER NOT NULL,
        motivation INTEGER NOT NULL,
        self_harm_thoughts INTEGER NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE symptom_metrics (
        id TEXT PRIMARY KEY,
        entry_id TEXT NOT NULL,
        category TEXT NOT NULL,
        metric TEXT NOT NULL,
        value INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        UNIQUE(entry_id, category, metric),
        FOREIGN KEY(entry_id) REFERENCES daily_entries(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE events (
        id TEXT PRIMARY KEY,
        type TEXT NOT NULL,
        started_at TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        duration_minutes INTEGER NOT NULL,
        intensity INTEGER NOT NULL,
        trigger TEXT NOT NULL DEFAULT '',
        body_reactions_json TEXT NOT NULL DEFAULT '[]',
        thoughts TEXT NOT NULL DEFAULT '',
        actions_json TEXT NOT NULL DEFAULT '[]',
        recovery_minutes INTEGER NOT NULL,
        tags_json TEXT NOT NULL DEFAULT '[]',
        notes TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE tags (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL UNIQUE
      )
    ''');

    await db.execute('''
      CREATE TABLE entry_tags (
        entry_id TEXT NOT NULL,
        tag_id TEXT NOT NULL,
        PRIMARY KEY(entry_id, tag_id),
        FOREIGN KEY(entry_id) REFERENCES daily_entries(id) ON DELETE CASCADE,
        FOREIGN KEY(tag_id) REFERENCES tags(id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_daily_entries_date ON daily_entries(date)',
    );
    await db.execute(
      'CREATE INDEX idx_events_started_at ON events(started_at)',
    );
    await db.execute(
      'CREATE INDEX idx_symptom_metrics_entry ON symptom_metrics(entry_id)',
    );
  }
}
