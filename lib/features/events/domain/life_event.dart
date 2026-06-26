import '../../../core/time/date_formats.dart';

const eventTypeLabels = {
  'conflict': 'Конфликт',
  'social_overload': 'Социальная перегрузка',
  'sensory_overload': 'Сенсорная перегрузка',
  'shutdown': 'Shutdown',
  'meltdown': 'Meltdown',
  'panic_like_episode': 'Паникоподобный эпизод',
  'depressive_drop': 'Резкий спад',
  'energy_spike': 'Подъём энергии',
  'impulsive_action': 'Импульсивность',
  'sleep_disruption': 'Сбой сна',
  'productive_hyperfocus': 'Гиперфокус',
  'task_paralysis': 'Task paralysis',
  'other': 'Другое',
};

class LifeEvent {
  LifeEvent({
    required this.id,
    required this.type,
    required this.startedAt,
    required this.createdAt,
    required this.updatedAt,
    required this.durationMinutes,
    required this.intensity,
    required this.trigger,
    required this.bodyReactions,
    required this.thoughts,
    required this.actions,
    required this.recoveryMinutes,
    required this.tags,
    required this.notes,
  });

  factory LifeEvent.empty() {
    final now = DateTime.now();
    return LifeEvent(
      id: 'event_${now.microsecondsSinceEpoch}',
      type: 'sensory_overload',
      startedAt: now,
      createdAt: now,
      updatedAt: now,
      durationMinutes: 30,
      intensity: 5,
      trigger: '',
      bodyReactions: const [],
      thoughts: '',
      actions: const [],
      recoveryMinutes: 30,
      tags: const [],
      notes: '',
    );
  }

  final String id;
  final String type;
  final DateTime startedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int durationMinutes;
  final int intensity;
  final String trigger;
  final List<String> bodyReactions;
  final String thoughts;
  final List<String> actions;
  final int recoveryMinutes;
  final List<String> tags;
  final String notes;

  String get typeLabel => eventTypeLabels[type] ?? type;

  LifeEvent copyWith({
    String? type,
    DateTime? startedAt,
    DateTime? updatedAt,
    int? durationMinutes,
    int? intensity,
    String? trigger,
    List<String>? bodyReactions,
    String? thoughts,
    List<String>? actions,
    int? recoveryMinutes,
    List<String>? tags,
    String? notes,
  }) {
    return LifeEvent(
      id: id,
      type: type ?? this.type,
      startedAt: startedAt ?? this.startedAt,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      intensity: intensity ?? this.intensity,
      trigger: trigger ?? this.trigger,
      bodyReactions: bodyReactions ?? this.bodyReactions,
      thoughts: thoughts ?? this.thoughts,
      actions: actions ?? this.actions,
      recoveryMinutes: recoveryMinutes ?? this.recoveryMinutes,
      tags: tags ?? this.tags,
      notes: notes ?? this.notes,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'schema_version': 1,
      'id': id,
      'type': type,
      'type_label': typeLabel,
      'started_at': startedAt.toIso8601String(),
      'date': dayKey(startedAt),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'duration_minutes': durationMinutes,
      'intensity': intensity,
      'trigger': trigger,
      'body_reactions': bodyReactions,
      'thoughts': thoughts,
      'actions': actions,
      'recovery_minutes': recoveryMinutes,
      'tags': tags,
      'notes': notes,
    };
  }
}
