import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';
import '../../../core/time/date_formats.dart';
import '../domain/daily_entry.dart';

final dailyRepositoryProvider = Provider<DailyRepository>((ref) {
  return DailyRepository(ref.watch(appDatabaseProvider));
});

final dailyEntriesProvider = FutureProvider<List<DailyEntry>>((ref) async {
  return ref.watch(dailyRepositoryProvider).listEntries();
});

final todayEntryProvider = FutureProvider<DailyEntry>((ref) async {
  final today = DateTime.now();
  final entry = await ref.watch(dailyRepositoryProvider).entryForDate(today);
  return entry ?? DailyEntry.emptyFor(today);
});

final dailyEntryForDateProvider = FutureProvider.family<DailyEntry, DateTime>((
  ref,
  date,
) async {
  final entry = await ref.watch(dailyRepositoryProvider).entryForDate(date);
  return entry ?? DailyEntry.emptyFor(date);
});

class DailyRepository {
  DailyRepository(this._database);

  final AppDatabase _database;

  Future<List<DailyEntry>> listEntries({
    DateTime? from,
    DateTime? to,
    int? limit,
  }) async {
    final db = await _database.instance;
    final where = <String>[];
    final args = <Object?>[];

    if (from != null) {
      where.add('date >= ?');
      args.add(dayKey(from));
    }
    if (to != null) {
      where.add('date <= ?');
      args.add(dayKey(to));
    }

    final rows = await db.query(
      'daily_entries',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args,
      orderBy: 'date DESC',
      limit: limit,
    );

    final entries = <DailyEntry>[];
    for (final row in rows) {
      entries.add(await _hydrateEntry(db, row));
    }
    return entries;
  }

  Future<DailyEntry?> entryForDate(DateTime date) async {
    final db = await _database.instance;
    final rows = await db.query(
      'daily_entries',
      where: 'date = ?',
      whereArgs: [dayKey(date)],
      limit: 1,
    );

    if (rows.isEmpty) return null;
    return _hydrateEntry(db, rows.first);
  }

  Future<void> upsert(DailyEntry entry) async {
    final db = await _database.instance;
    final now = DateTime.now();
    final saved = _syncLegacyValues(entry.copyWith(updatedAt: now));

    await db.transaction((txn) async {
      await txn.insert(
        'daily_entries',
        _entryToRow(saved),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      await txn.delete(
        'symptom_metrics',
        where: 'entry_id = ?',
        whereArgs: [saved.id],
      );
      await _saveMetrics(txn, saved.id, 'depression', saved.depression, now);
      await _saveMetrics(txn, saved.id, 'hypomania', saved.hypomania, now);
      await _saveMetrics(
        txn,
        saved.id,
        'autism_related',
        saved.autismRelated,
        now,
      );

      await txn.delete(
        'tracking_values',
        where: 'entry_id = ?',
        whereArgs: [saved.id],
      );
      final parameterRows = await txn.query(
        'tracking_parameters',
        columns: ['id', 'current_version'],
      );
      final versions = {
        for (final row in parameterRows)
          row['id']! as String: row['current_version']! as int,
      };
      for (final value in saved.parameterValues.entries) {
        final version = versions[value.key];
        if (version == null) continue;
        await txn.insert('tracking_values', {
          'entry_id': saved.id,
          'parameter_id': value.key,
          'parameter_version_id': '${value.key}_v$version',
          'value_json': jsonEncode(value.value),
          'updated_at': now.toIso8601String(),
        });
      }

      await txn.delete(
        'entry_tags',
        where: 'entry_id = ?',
        whereArgs: [saved.id],
      );
      for (final tag
          in saved.tags.map(_cleanTag).where((tag) => tag.isNotEmpty).toSet()) {
        final tagId = 'tag_$tag';
        await txn.insert(
            'tags',
            {
              'id': tagId,
              'name': tag,
            },
            conflictAlgorithm: ConflictAlgorithm.ignore);
        await txn.insert(
            'entry_tags',
            {
              'entry_id': saved.id,
              'tag_id': tagId,
            },
            conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
  }

  Future<void> deleteAll() => _database.deleteAllData();

  Map<String, Object?> _entryToRow(DailyEntry entry) {
    return {
      'id': entry.id,
      'date': dayKey(entry.date),
      'timezone': entry.timezone,
      'created_at': entry.createdAt.toIso8601String(),
      'updated_at': entry.updatedAt.toIso8601String(),
      'mood': entry.mood,
      'energy': entry.energy,
      'anxiety': entry.anxiety,
      'irritability': entry.irritability,
      'stress': entry.stress,
      'sleep_hours': entry.sleepHours,
      'sleep_quality': entry.sleepQuality,
      'social_load': entry.socialLoad,
      'sensory_load': entry.sensoryLoad,
      'productivity': entry.productivity,
      'concentration': entry.concentration,
      'motivation': entry.motivation,
      'self_harm_thoughts': entry.selfHarmThoughts,
      'notes': entry.notes,
    };
  }

  Future<void> _saveMetrics(
    Transaction txn,
    String entryId,
    String category,
    Map<String, int> values,
    DateTime now,
  ) async {
    for (final metric in values.entries) {
      await txn.insert(
          'symptom_metrics',
          {
            'id': '${entryId}_${category}_${metric.key}',
            'entry_id': entryId,
            'category': category,
            'metric': metric.key,
            'value': metric.value,
            'created_at': now.toIso8601String(),
            'updated_at': now.toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<DailyEntry> _hydrateEntry(
    Database db,
    Map<String, Object?> row,
  ) async {
    final metrics = await db.query(
      'symptom_metrics',
      where: 'entry_id = ?',
      whereArgs: [row['id']],
    );
    final tags = await db.rawQuery(
      '''
      SELECT tags.name
      FROM tags
      INNER JOIN entry_tags ON entry_tags.tag_id = tags.id
      WHERE entry_tags.entry_id = ?
      ORDER BY tags.name ASC
      ''',
      [row['id']],
    );
    final trackedValues = await db.query(
      'tracking_values',
      where: 'entry_id = ?',
      whereArgs: [row['id']],
    );

    Map<String, int> category(String name) {
      return {
        for (final metric in metrics.where(
          (metric) => metric['category'] == name,
        ))
          metric['metric']! as String: metric['value']! as int,
      };
    }

    return DailyEntry(
      id: row['id']! as String,
      date: DateTime.parse(row['date']! as String),
      timezone: row['timezone']! as String,
      createdAt: DateTime.parse(row['created_at']! as String),
      updatedAt: DateTime.parse(row['updated_at']! as String),
      mood: row['mood']! as int,
      energy: row['energy']! as int,
      anxiety: row['anxiety']! as int,
      irritability: row['irritability']! as int,
      stress: row['stress']! as int,
      sleepHours: (row['sleep_hours']! as num).toDouble(),
      sleepQuality: row['sleep_quality']! as int,
      socialLoad: row['social_load']! as int,
      sensoryLoad: row['sensory_load']! as int,
      productivity: row['productivity']! as int,
      concentration: row['concentration']! as int,
      motivation: row['motivation']! as int,
      selfHarmThoughts: row['self_harm_thoughts']! as int,
      depression: category('depression'),
      hypomania: category('hypomania'),
      autismRelated: category('autism_related'),
      parameterValues: {
        for (final value in trackedValues)
          value['parameter_id']! as String:
              jsonDecode(value['value_json']! as String),
      },
      tags: tags.map((tag) => tag['name']! as String).toList(),
      notes: row['notes']! as String,
    );
  }

  String _cleanTag(String tag) =>
      tag.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');

  DailyEntry _syncLegacyValues(DailyEntry entry) {
    int integer(String id, int fallback) {
      final value = entry.parameterValues[id];
      return value is num ? value.round() : fallback;
    }

    double decimal(String id, double fallback) {
      final value = entry.parameterValues[id];
      return value is num ? value.toDouble() : fallback;
    }

    return entry.copyWith(
      mood: integer('mood', entry.mood),
      energy: integer('energy', entry.energy),
      anxiety: integer('anxiety', entry.anxiety),
      irritability: integer('irritability', entry.irritability),
      stress: integer('stress', entry.stress),
      sleepHours: decimal('sleep_hours', entry.sleepHours),
      sleepQuality: integer('sleep_quality', entry.sleepQuality),
      socialLoad: integer('social_load', entry.socialLoad),
      sensoryLoad: integer('sensory_load', entry.sensoryLoad),
      productivity: integer('productivity', entry.productivity),
      concentration: integer('concentration', entry.concentration),
      motivation: integer('motivation', entry.motivation),
      selfHarmThoughts: integer(
        'self_harm_thoughts',
        entry.selfHarmThoughts,
      ),
    );
  }
}
