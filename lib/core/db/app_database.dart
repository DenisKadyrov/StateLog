import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

class AppDatabase {
  AppDatabase(this._secureStorage);

  static const schemaVersion = 2;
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
        await _createLegacySchema(db);
        await _createTrackingSchema(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 1) {
          await _createLegacySchema(db);
        }
        if (oldVersion < 2) {
          await _createTrackingSchema(db);
          await _migrateLegacyTrackingData(db);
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
      await txn.delete('tracking_values');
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
    final passphrase =
        bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    await _secureStorage.write(key: _passphraseKey, value: passphrase);
    return passphrase;
  }

  Future<void> _createLegacySchema(Database db) async {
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

  Future<void> _createTrackingSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS tracking_parameters (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        kind TEXT NOT NULL,
        active INTEGER NOT NULL DEFAULT 1,
        archived INTEGER NOT NULL DEFAULT 0,
        position INTEGER NOT NULL,
        current_version INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS tracking_parameter_versions (
        id TEXT PRIMARY KEY,
        parameter_id TEXT NOT NULL,
        version INTEGER NOT NULL,
        config_json TEXT NOT NULL,
        created_at TEXT NOT NULL,
        UNIQUE(parameter_id, version),
        FOREIGN KEY(parameter_id)
          REFERENCES tracking_parameters(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS tracking_values (
        entry_id TEXT NOT NULL,
        parameter_id TEXT NOT NULL,
        parameter_version_id TEXT NOT NULL,
        value_json TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        PRIMARY KEY(entry_id, parameter_id),
        FOREIGN KEY(entry_id) REFERENCES daily_entries(id) ON DELETE CASCADE,
        FOREIGN KEY(parameter_id)
          REFERENCES tracking_parameters(id) ON DELETE RESTRICT,
        FOREIGN KEY(parameter_version_id)
          REFERENCES tracking_parameter_versions(id) ON DELETE RESTRICT
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_tracking_values_parameter '
      'ON tracking_values(parameter_id)',
    );
  }

  Future<void> _migrateLegacyTrackingData(Database db) async {
    final now = DateTime.now().toIso8601String();
    for (final parameter in _legacyParameters) {
      final id = parameter['id']! as String;
      await db.insert(
        'tracking_parameters',
        {
          'id': id,
          'name': parameter['name'],
          'kind': parameter['kind'],
          'active': 1,
          'archived': 0,
          'position': parameter['position'],
          'current_version': 1,
          'created_at': now,
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      await db.insert(
        'tracking_parameter_versions',
        {
          'id': '${id}_v1',
          'parameter_id': id,
          'version': 1,
          'config_json': jsonEncode(parameter['config']),
          'created_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    final entries = await db.query('daily_entries');
    for (final entry in entries) {
      for (final parameter in _legacyParameters) {
        final id = parameter['id']! as String;
        await db.insert(
          'tracking_values',
          {
            'entry_id': entry['id'],
            'parameter_id': id,
            'parameter_version_id': '${id}_v1',
            'value_json': jsonEncode(entry[id]),
            'updated_at': entry['updated_at'],
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    }
  }

  static const List<Map<String, Object?>> _legacyParameters = [
    {
      'id': 'mood',
      'name': 'Настроение',
      'kind': 'scale',
      'position': 0,
      'config': {
        'min': -5,
        'max': 5,
        'step': 1,
        'default': 0,
        'unit': '',
        'min_label': 'спад',
        'max_label': 'подъём',
        'options': <Object?>[],
      },
    },
    {
      'id': 'energy',
      'name': 'Энергия',
      'kind': 'scale',
      'position': 1,
      'config': {
        'min': 0,
        'max': 10,
        'step': 1,
        'default': 5,
        'unit': '',
        'min_label': '',
        'max_label': '',
        'options': <Object?>[],
      },
    },
    {
      'id': 'anxiety',
      'name': 'Тревога',
      'kind': 'scale',
      'position': 2,
      'config': {
        'min': 0,
        'max': 10,
        'step': 1,
        'default': 0,
        'unit': '',
        'min_label': '',
        'max_label': '',
        'options': <Object?>[],
      },
    },
    {
      'id': 'irritability',
      'name': 'Раздражительность',
      'kind': 'scale',
      'position': 3,
      'config': {
        'min': 0,
        'max': 10,
        'step': 1,
        'default': 0,
        'unit': '',
        'min_label': '',
        'max_label': '',
        'options': <Object?>[],
      },
    },
    {
      'id': 'sleep_hours',
      'name': 'Сон',
      'kind': 'number',
      'position': 4,
      'config': {
        'min': 0,
        'max': 24,
        'step': 0.5,
        'default': 7,
        'unit': 'ч',
        'min_label': '',
        'max_label': '',
        'options': <Object?>[],
      },
    },
    {
      'id': 'social_load',
      'name': 'Социальная нагрузка',
      'kind': 'scale',
      'position': 5,
      'config': {
        'min': 0,
        'max': 10,
        'step': 1,
        'default': 0,
        'unit': '',
        'min_label': '',
        'max_label': '',
        'options': <Object?>[],
      },
    },
    {
      'id': 'sensory_load',
      'name': 'Сенсорная нагрузка',
      'kind': 'scale',
      'position': 6,
      'config': {
        'min': 0,
        'max': 10,
        'step': 1,
        'default': 0,
        'unit': '',
        'min_label': '',
        'max_label': '',
        'options': <Object?>[],
      },
    },
  ];
}
