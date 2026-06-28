import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';
import '../domain/tracking_parameter.dart';

final trackingParameterRepositoryProvider =
    Provider<TrackingParameterRepository>((ref) {
  return TrackingParameterRepository(ref.watch(appDatabaseProvider));
});

final trackingParametersProvider =
    FutureProvider<List<TrackingParameter>>((ref) {
  return ref.watch(trackingParameterRepositoryProvider).list();
});

class TrackingParameterRepository {
  TrackingParameterRepository(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();

  Future<List<TrackingParameter>> list() async {
    final db = await _database.instance;
    final rows = await db.rawQuery('''
      SELECT p.*, v.config_json
      FROM tracking_parameters p
      INNER JOIN tracking_parameter_versions v
        ON v.parameter_id = p.id
       AND v.version = p.current_version
      WHERE p.archived = 0
      ORDER BY p.position ASC, p.created_at ASC
    ''');

    return rows.map(_fromRow).toList();
  }

  Future<void> saveInitial(List<TrackingParameter> parameters) async {
    _validateSet(parameters);
    final db = await _database.instance;
    await db.transaction((txn) async {
      final count = Sqflite.firstIntValue(
            await txn.rawQuery('SELECT COUNT(*) FROM tracking_parameters'),
          ) ??
          0;
      if (count > 0) return;

      for (var index = 0; index < parameters.length; index++) {
        await _insert(
          txn,
          parameters[index].copyWith(position: index, version: 1),
        );
      }
    });
  }

  Future<void> create(TrackingParameter parameter) async {
    parameter.validate();
    final db = await _database.instance;
    final position = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COALESCE(MAX(position), -1) + 1 FROM tracking_parameters',
          ),
        ) ??
        0;
    final saved = parameter.copyWith(
      id: parameter.id.isEmpty ? _newId() : parameter.id,
      position: position,
      version: 1,
    );
    await db.transaction((txn) => _insert(txn, saved));
  }

  Future<void> update(TrackingParameter parameter) async {
    parameter.validate();
    final db = await _database.instance;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'tracking_parameters',
        where: 'id = ?',
        whereArgs: [parameter.id],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw StateError('Параметр не найден');
      }
      final nextVersion = (rows.first['current_version']! as int) + 1;
      final saved = parameter.copyWith(version: nextVersion);
      await txn.update(
        'tracking_parameters',
        _parameterRow(saved),
        where: 'id = ?',
        whereArgs: [saved.id],
      );
      await _insertVersion(txn, saved);
    });
  }

  Future<void> setActive(String id, bool active) async {
    final db = await _database.instance;
    await db.update(
      'tracking_parameters',
      {
        'active': active ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> reorder(List<String> orderedIds) async {
    final db = await _database.instance;
    await db.transaction((txn) async {
      for (var index = 0; index < orderedIds.length; index++) {
        await txn.update(
          'tracking_parameters',
          {
            'position': index,
            'updated_at': DateTime.now().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [orderedIds[index]],
        );
      }
    });
  }

  Future<void> importConfiguration(
    List<TrackingParameter> imported, {
    required bool replace,
  }) async {
    _validateSet(imported);
    final db = await _database.instance;
    await db.transaction((txn) async {
      if (replace) {
        await txn.update(
          'tracking_parameters',
          {
            'active': 0,
            'archived': 1,
            'updated_at': DateTime.now().toIso8601String(),
          },
        );
      }

      final positionRows = await txn.rawQuery(
        'SELECT COALESCE(MAX(position), -1) AS max_position '
        'FROM tracking_parameters',
      );
      var nextPosition =
          (positionRows.first['max_position']! as int) + (replace ? 0 : 1);

      for (var index = 0; index < imported.length; index++) {
        final source = imported[index];
        final existing = await txn.query(
          'tracking_parameters',
          where: 'id = ?',
          whereArgs: [source.id],
          limit: 1,
        );

        if (replace && existing.isNotEmpty) {
          final nextVersion = (existing.first['current_version']! as int) + 1;
          final saved = source.copyWith(
            position: index,
            version: nextVersion,
          );
          await txn.update(
            'tracking_parameters',
            _parameterRow(saved),
            where: 'id = ?',
            whereArgs: [saved.id],
          );
          await _insertVersion(txn, saved);
          continue;
        }

        final saved = source.copyWith(
          id: existing.isEmpty ? source.id : _newId(),
          position: replace ? index : nextPosition++,
          version: 1,
        );
        await _insert(txn, saved);
      }
    });
  }

  Future<void> _insert(
    DatabaseExecutor executor,
    TrackingParameter parameter,
  ) async {
    final now = DateTime.now().toIso8601String();
    await executor.insert('tracking_parameters', {
      ..._parameterRow(parameter),
      'created_at': now,
    });
    await _insertVersion(executor, parameter);
  }

  Future<void> _insertVersion(
    DatabaseExecutor executor,
    TrackingParameter parameter,
  ) {
    return executor.insert('tracking_parameter_versions', {
      'id': '${parameter.id}_v${parameter.version}',
      'parameter_id': parameter.id,
      'version': parameter.version,
      'config_json': jsonEncode(parameter.toConfigJson()),
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Map<String, Object?> _parameterRow(TrackingParameter parameter) {
    return {
      'id': parameter.id,
      'name': parameter.name.trim(),
      'kind': parameter.kind.wireName,
      'active': parameter.active ? 1 : 0,
      'archived': 0,
      'position': parameter.position,
      'current_version': parameter.version,
      'updated_at': DateTime.now().toIso8601String(),
    };
  }

  TrackingParameter _fromRow(Map<String, Object?> row) {
    final config = Map<String, Object?>.from(
      jsonDecode(row['config_json']! as String) as Map,
    );
    final parameter = TrackingParameter.fromStorage(row: row, config: config);
    parameter.validate();
    return parameter;
  }

  void _validateSet(List<TrackingParameter> parameters) {
    if (parameters.isEmpty) {
      throw const FormatException('В конфигурации нет параметров');
    }
    for (final parameter in parameters) {
      parameter.validate();
    }
    if (!parameters.any((parameter) => parameter.active)) {
      throw const FormatException('Нужен хотя бы один активный параметр');
    }
    final ids = parameters.map((parameter) => parameter.id).toSet();
    if (ids.length != parameters.length) {
      throw const FormatException('ID параметров должны быть уникальными');
    }
  }

  String _newId() => 'parameter_${_uuid.v4()}';
}
