import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../features/daily/data/daily_repository.dart';
import '../../features/daily/domain/daily_entry.dart';
import '../../features/events/data/event_repository.dart';
import '../../features/events/domain/life_event.dart';
import '../../features/reports/domain/period_report.dart';

final exportServiceProvider = Provider<ExportService>((ref) {
  return ExportService(
    ref.watch(dailyRepositoryProvider),
    ref.watch(eventRepositoryProvider),
  );
});

class ExportService {
  ExportService(this._dailyRepository, this._eventRepository);

  final DailyRepository _dailyRepository;
  final EventRepository _eventRepository;

  Future<void> shareJson({
    required DateTime from,
    required DateTime to,
    PeriodReport? report,
  }) async {
    final entries = await _dailyRepository.listEntries(from: from, to: to);
    final events = await _eventRepository.listEvents(from: from, to: to);
    final payload = {
      'schema_version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'period': {'from': from.toIso8601String(), 'to': to.toIso8601String()},
      'report': report?.toJson(),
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
    final rows = <List<Object?>>[_csvHeader, ...entries.map(_entryToCsvRow)];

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

  static const _csvHeader = [
    'date',
    'mood',
    'energy',
    'anxiety',
    'irritability',
    'stress',
    'sleep_hours',
    'sleep_quality',
    'social_load',
    'sensory_load',
    'productivity',
    'concentration',
    'motivation',
    'loss_of_interest',
    'fatigue',
    'self_criticism',
    'elevated_mood',
    'reduced_need_for_sleep',
    'racing_thoughts',
    'impulsivity',
    'sensory_overload',
    'social_exhaustion',
    'masking_level',
    'shutdown',
    'meltdown',
    'possible_hypomania_pattern',
    'tags',
    'notes',
  ];

  List<Object?> _entryToCsvRow(DailyEntry entry) {
    return [
      entry.date.toIso8601String().split('T').first,
      entry.mood,
      entry.energy,
      entry.anxiety,
      entry.irritability,
      entry.stress,
      entry.sleepHours,
      entry.sleepQuality,
      entry.socialLoad,
      entry.sensoryLoad,
      entry.productivity,
      entry.concentration,
      entry.motivation,
      entry.depression['loss_of_interest'] ?? 0,
      entry.depression['fatigue'] ?? 0,
      entry.depression['self_criticism'] ?? 0,
      entry.hypomania['elevated_mood'] ?? 0,
      entry.hypomania['reduced_need_for_sleep'] ?? 0,
      entry.hypomania['racing_thoughts'] ?? 0,
      entry.hypomania['impulsivity'] ?? 0,
      entry.autismRelated['sensory_overload'] ?? 0,
      entry.autismRelated['social_exhaustion'] ?? 0,
      entry.autismRelated['masking_level'] ?? 0,
      entry.autismRelated['shutdown'] ?? 0,
      entry.autismRelated['meltdown'] ?? 0,
      entry.possibleHypomaniaPattern,
      entry.tags.join('|'),
      entry.notes,
    ];
  }
}
