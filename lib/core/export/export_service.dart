import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../features/daily/data/daily_repository.dart';
import '../../features/daily/domain/daily_entry.dart';
import '../../features/events/data/event_repository.dart';
import '../../features/parameters/data/tracking_parameter_repository.dart';
import '../../features/parameters/domain/tracking_parameter.dart';
import '../../features/reports/domain/period_report.dart';

final exportServiceProvider = Provider<ExportService>((ref) {
  return ExportService(
    ref.watch(dailyRepositoryProvider),
    ref.watch(eventRepositoryProvider),
    ref.watch(trackingParameterRepositoryProvider),
  );
});

class ExportService {
  ExportService(
    this._dailyRepository,
    this._eventRepository,
    this._parameterRepository,
  );

  final DailyRepository _dailyRepository;
  final EventRepository _eventRepository;
  final TrackingParameterRepository _parameterRepository;

  Future<void> shareJson({
    required DateTime from,
    required DateTime to,
    PeriodReport? report,
  }) async {
    final entries = await _dailyRepository.listEntries(from: from, to: to);
    final events = await _eventRepository.listEvents(from: from, to: to);
    final parameters = await _parameterRepository.list();
    final payload = {
      'schema_version': 2,
      'exported_at': DateTime.now().toIso8601String(),
      'period': {'from': from.toIso8601String(), 'to': to.toIso8601String()},
      'report': report?.toJson(),
      'parameter_configuration': {
        'schema_version': 1,
        'type': 'statelog_parameter_config',
        'parameters':
            parameters.map((parameter) => parameter.toExportJson()).toList(),
      },
      'daily_entries': entries.map((entry) => entry.toJson()).toList(),
      'events': events.map((event) => event.toJson()).toList(),
    };

    final file = await _writeFile(
      name: 'statelog_export_${DateTime.now().millisecondsSinceEpoch}.json',
      contents: const JsonEncoder.withIndent('  ').convert(payload),
    );
    await Share.shareXFiles([
      XFile(file.path),
    ], subject: 'StateLog JSON export');
  }

  Future<void> shareCsv({required DateTime from, required DateTime to}) async {
    final entries = await _dailyRepository.listEntries(from: from, to: to);
    final parameters = await _parameterRepository.list();
    final rows = <List<Object?>>[
      [
        'date',
        ...parameters.map((parameter) => parameter.name),
        'tags',
        'notes',
      ],
      ...entries.map((entry) => _entryToCsvRow(entry, parameters)),
    ];

    final file = await _writeFile(
      name: 'statelog_daily_${DateTime.now().millisecondsSinceEpoch}.csv',
      contents: const ListToCsvConverter().convert(rows),
    );
    await Share.shareXFiles([XFile(file.path)], subject: 'StateLog CSV export');
  }

  Future<File> _writeFile({
    required String name,
    required String contents,
  }) async {
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/$name');
    return file.writeAsString(contents, flush: true);
  }

  List<Object?> _entryToCsvRow(
    DailyEntry entry,
    List<TrackingParameter> parameters,
  ) {
    return [
      entry.date.toIso8601String().split('T').first,
      for (final parameter in parameters)
        _csvValue(parameter, entry.parameterValues[parameter.id]),
      entry.tags.join('|'),
      entry.notes,
    ];
  }

  Object? _csvValue(TrackingParameter parameter, Object? value) {
    if (value == null) return null;
    return switch (parameter.kind) {
      TrackingParameterKind.scale || TrackingParameterKind.number => value,
      TrackingParameterKind.boolean => value == true ? 1 : 0,
      TrackingParameterKind.choice => parameter.formatValue(value),
    };
  }
}
