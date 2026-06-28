import '../../../core/time/date_formats.dart';

class DailyEntry {
  DailyEntry({
    required this.id,
    required this.date,
    required this.timezone,
    required this.createdAt,
    required this.updatedAt,
    required this.mood,
    required this.energy,
    required this.anxiety,
    required this.irritability,
    required this.stress,
    required this.sleepHours,
    required this.sleepQuality,
    required this.socialLoad,
    required this.sensoryLoad,
    required this.productivity,
    required this.concentration,
    required this.motivation,
    required this.selfHarmThoughts,
    required this.depression,
    required this.hypomania,
    required this.autismRelated,
    required this.parameterValues,
    required this.tags,
    required this.notes,
  });

  factory DailyEntry.emptyFor(DateTime date) {
    final now = DateTime.now();
    final localDate = DateTime(date.year, date.month, date.day);

    return DailyEntry(
      id: 'day_${dayKey(localDate)}',
      date: localDate,
      timezone: localTimezoneName(now),
      createdAt: now,
      updatedAt: now,
      mood: 0,
      energy: 5,
      anxiety: 0,
      irritability: 0,
      stress: 0,
      sleepHours: 7,
      sleepQuality: 5,
      socialLoad: 0,
      sensoryLoad: 0,
      productivity: 5,
      concentration: 5,
      motivation: 5,
      selfHarmThoughts: 0,
      depression: const {
        'loss_of_interest': 0,
        'fatigue': 0,
        'self_criticism': 0,
        'appetite_change': 0,
        'sleep_problem': 0,
      },
      hypomania: const {
        'elevated_mood': 0,
        'reduced_need_for_sleep': 0,
        'racing_thoughts': 0,
        'impulsivity': 0,
        'talkativeness': 0,
        'increased_goal_directed_activity': 0,
      },
      autismRelated: const {
        'sensory_overload': 0,
        'social_exhaustion': 0,
        'masking_level': 0,
        'routine_disruption': 0,
        'difficulty_switching_tasks': 0,
        'shutdown': 0,
        'meltdown': 0,
      },
      parameterValues: const {},
      tags: const [],
      notes: '',
    );
  }

  final String id;
  final DateTime date;
  final String timezone;
  final DateTime createdAt;
  final DateTime updatedAt;

  final int mood;
  final int energy;
  final int anxiety;
  final int irritability;
  final int stress;

  final double sleepHours;
  final int sleepQuality;
  final int socialLoad;
  final int sensoryLoad;
  final int productivity;
  final int concentration;
  final int motivation;
  final int selfHarmThoughts;

  final Map<String, int> depression;
  final Map<String, int> hypomania;
  final Map<String, int> autismRelated;
  final Map<String, Object?> parameterValues;
  final List<String> tags;
  final String notes;

  bool get possibleHypomaniaPattern {
    final elevatedMood = hypomania['elevated_mood'] ?? 0;
    return sleepHours < 6 &&
        energy >= 8 &&
        (elevatedMood >= 7 || irritability >= 7);
  }

  bool get safetyAttentionNeeded => selfHarmThoughts >= 2;

  int get overloadScore {
    final sensoryOverload = _highest(
      sensoryLoad,
      autismRelated['sensory_overload'] ?? 0,
    );
    final socialExhaustion = _highest(
      socialLoad,
      autismRelated['social_exhaustion'] ?? 0,
    );
    return ((sensoryOverload + socialExhaustion) / 2).round();
  }

  int _highest(int first, int second) => first >= second ? first : second;

  DailyEntry copyWith({
    DateTime? updatedAt,
    int? mood,
    int? energy,
    int? anxiety,
    int? irritability,
    int? stress,
    double? sleepHours,
    int? sleepQuality,
    int? socialLoad,
    int? sensoryLoad,
    int? productivity,
    int? concentration,
    int? motivation,
    int? selfHarmThoughts,
    Map<String, int>? depression,
    Map<String, int>? hypomania,
    Map<String, int>? autismRelated,
    Map<String, Object?>? parameterValues,
    List<String>? tags,
    String? notes,
  }) {
    return DailyEntry(
      id: id,
      date: date,
      timezone: timezone,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      mood: mood ?? this.mood,
      energy: energy ?? this.energy,
      anxiety: anxiety ?? this.anxiety,
      irritability: irritability ?? this.irritability,
      stress: stress ?? this.stress,
      sleepHours: sleepHours ?? this.sleepHours,
      sleepQuality: sleepQuality ?? this.sleepQuality,
      socialLoad: socialLoad ?? this.socialLoad,
      sensoryLoad: sensoryLoad ?? this.sensoryLoad,
      productivity: productivity ?? this.productivity,
      concentration: concentration ?? this.concentration,
      motivation: motivation ?? this.motivation,
      selfHarmThoughts: selfHarmThoughts ?? this.selfHarmThoughts,
      depression: depression ?? this.depression,
      hypomania: hypomania ?? this.hypomania,
      autismRelated: autismRelated ?? this.autismRelated,
      parameterValues: parameterValues ?? this.parameterValues,
      tags: tags ?? this.tags,
      notes: notes ?? this.notes,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'schema_version': 1,
      'id': id,
      'date': dayKey(date),
      'timezone': timezone,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'daily': {
        'mood': mood,
        'energy': energy,
        'anxiety': anxiety,
        'irritability': irritability,
        'stress': stress,
        'sleep_hours': sleepHours,
        'sleep_quality': sleepQuality,
        'social_load': socialLoad,
        'sensory_load': sensoryLoad,
        'productivity': productivity,
        'concentration': concentration,
        'motivation': motivation,
        'self_harm_thoughts': selfHarmThoughts,
      },
      'depression': depression,
      'hypomania': hypomania,
      'autism_related': autismRelated,
      'parameter_values': parameterValues,
      'tags': tags,
      'notes': notes,
      'flags': {
        'possible_hypomania_pattern': possibleHypomaniaPattern,
        'safety_attention_needed': safetyAttentionNeeded,
      },
    };
  }
}
