import '../../daily/domain/daily_entry.dart';
import '../../events/domain/life_event.dart';
import '../../parameters/domain/tracking_parameter.dart';

class PeriodReport {
  PeriodReport({
    required this.from,
    required this.to,
    required this.entryCount,
    required this.eventCount,
    required this.averageMood,
    required this.averageSleep,
    required this.averageEnergy,
    required this.highAnxietyDays,
    required this.highEnergyLowSleepDays,
    required this.overloadDays,
    required this.possibleHypomaniaDays,
    required this.parameterAverages,
    required this.activeParameterIds,
    required this.frequentTags,
    required this.triggerHints,
  });

  factory PeriodReport.fromData({
    required DateTime from,
    required DateTime to,
    required List<DailyEntry> entries,
    required List<LifeEvent> events,
    List<TrackingParameter> parameters = const [],
  }) {
    final tags = <String, int>{};
    final triggers = <String, int>{};

    for (final entry in entries) {
      for (final tag in entry.tags) {
        tags[tag] = (tags[tag] ?? 0) + 1;
      }
    }

    for (final event in events) {
      for (final tag in event.tags) {
        tags[tag] = (tags[tag] ?? 0) + 1;
      }
      final trigger = event.trigger.trim();
      if (trigger.isNotEmpty && trigger.length <= 42) {
        triggers[trigger] = (triggers[trigger] ?? 0) + 1;
      }
    }

    return PeriodReport(
      from: from,
      to: to,
      entryCount: entries.length,
      eventCount: events.length,
      averageMood: _avg(entries.map((entry) => entry.mood)),
      averageSleep: _avg(entries.map((entry) => entry.sleepHours)),
      averageEnergy: _avg(entries.map((entry) => entry.energy)),
      highAnxietyDays: entries.where((entry) => entry.anxiety >= 7).length,
      highEnergyLowSleepDays: entries
          .where((entry) => entry.energy >= 8 && entry.sleepHours < 6)
          .length,
      overloadDays: entries.where((entry) => entry.overloadScore >= 7).length,
      possibleHypomaniaDays:
          entries.where((entry) => entry.possibleHypomaniaPattern).length,
      parameterAverages: [
        for (final parameter in parameters.where(
          (parameter) =>
              parameter.kind == TrackingParameterKind.scale ||
              parameter.kind == TrackingParameterKind.number,
        ))
          if (_valuesFor(entries, parameter.id).isNotEmpty)
            ParameterAverage(
              id: parameter.id,
              name: parameter.name,
              unit: parameter.unit,
              average: _avg(_valuesFor(entries, parameter.id)),
              count: _valuesFor(entries, parameter.id).length,
            ),
      ],
      activeParameterIds: parameters.map((parameter) => parameter.id).toSet(),
      frequentTags: _top(tags),
      triggerHints: _top(triggers),
    );
  }

  final DateTime from;
  final DateTime to;
  final int entryCount;
  final int eventCount;
  final double averageMood;
  final double averageSleep;
  final double averageEnergy;
  final int highAnxietyDays;
  final int highEnergyLowSleepDays;
  final int overloadDays;
  final int possibleHypomaniaDays;
  final List<ParameterAverage> parameterAverages;
  final Set<String> activeParameterIds;
  final List<String> frequentTags;
  final List<String> triggerHints;

  Map<String, Object?> toJson() {
    return {
      'from': from.toIso8601String(),
      'to': to.toIso8601String(),
      'entry_count': entryCount,
      'event_count': eventCount,
      'average_mood': averageMood,
      'average_sleep': averageSleep,
      'average_energy': averageEnergy,
      'high_anxiety_days': highAnxietyDays,
      'high_energy_low_sleep_days': highEnergyLowSleepDays,
      'overload_days': overloadDays,
      'possible_hypomania_pattern_days': possibleHypomaniaDays,
      'parameter_averages':
          parameterAverages.map((summary) => summary.toJson()).toList(),
      'frequent_tags': frequentTags,
      'trigger_hints': triggerHints,
    };
  }

  static double _avg(Iterable<num> values) {
    if (values.isEmpty) return 0;
    return values.reduce((left, right) => left + right) / values.length;
  }

  static List<num> _valuesFor(
    List<DailyEntry> entries,
    String parameterId,
  ) {
    return entries
        .map((entry) => entry.parameterValues[parameterId])
        .whereType<num>()
        .toList();
  }

  static List<String> _top(Map<String, int> values) {
    final entries = values.entries.toList()
      ..sort((left, right) => right.value.compareTo(left.value));
    return entries.take(8).map((entry) => entry.key).toList();
  }
}

class ParameterAverage {
  const ParameterAverage({
    required this.id,
    required this.name,
    required this.unit,
    required this.average,
    required this.count,
  });

  final String id;
  final String name;
  final String unit;
  final double average;
  final int count;

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'name': name,
      'unit': unit,
      'average': average,
      'count': count,
    };
  }
}
