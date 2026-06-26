import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';
import '../domain/life_event.dart';

final eventRepositoryProvider = Provider<EventRepository>((ref) {
  return EventRepository(ref.watch(appDatabaseProvider));
});

final eventsProvider = FutureProvider<List<LifeEvent>>((ref) async {
  return ref.watch(eventRepositoryProvider).listEvents();
});

class EventRepository {
  EventRepository(this._database);

  final AppDatabase _database;

  Future<List<LifeEvent>> listEvents({
    DateTime? from,
    DateTime? to,
    int? limit,
  }) async {
    final db = await _database.instance;
    final where = <String>[];
    final args = <Object?>[];

    if (from != null) {
      where.add('started_at >= ?');
      args.add(from.toIso8601String());
    }
    if (to != null) {
      where.add('started_at <= ?');
      args.add(to.toIso8601String());
    }

    final rows = await db.query(
      'events',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args,
      orderBy: 'started_at DESC',
      limit: limit,
    );

    return rows.map(_eventFromRow).toList();
  }

  Future<void> upsert(LifeEvent event) async {
    final db = await _database.instance;
    final saved = event.copyWith(updatedAt: DateTime.now());
    await db.insert(
      'events',
      _eventToRow(saved),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Map<String, Object?> _eventToRow(LifeEvent event) {
    return {
      'id': event.id,
      'type': event.type,
      'started_at': event.startedAt.toIso8601String(),
      'created_at': event.createdAt.toIso8601String(),
      'updated_at': event.updatedAt.toIso8601String(),
      'duration_minutes': event.durationMinutes,
      'intensity': event.intensity,
      'trigger': event.trigger,
      'body_reactions_json': jsonEncode(event.bodyReactions),
      'thoughts': event.thoughts,
      'actions_json': jsonEncode(event.actions),
      'recovery_minutes': event.recoveryMinutes,
      'tags_json': jsonEncode(event.tags),
      'notes': event.notes,
    };
  }

  LifeEvent _eventFromRow(Map<String, Object?> row) {
    return LifeEvent(
      id: row['id']! as String,
      type: row['type']! as String,
      startedAt: DateTime.parse(row['started_at']! as String),
      createdAt: DateTime.parse(row['created_at']! as String),
      updatedAt: DateTime.parse(row['updated_at']! as String),
      durationMinutes: row['duration_minutes']! as int,
      intensity: row['intensity']! as int,
      trigger: row['trigger']! as String,
      bodyReactions: _decodeStringList(row['body_reactions_json']! as String),
      thoughts: row['thoughts']! as String,
      actions: _decodeStringList(row['actions_json']! as String),
      recoveryMinutes: row['recovery_minutes']! as int,
      tags: _decodeStringList(row['tags_json']! as String),
      notes: row['notes']! as String,
    );
  }

  List<String> _decodeStringList(String json) {
    final decoded = jsonDecode(json);
    if (decoded is! List) return const [];
    return decoded.whereType<String>().toList();
  }
}
