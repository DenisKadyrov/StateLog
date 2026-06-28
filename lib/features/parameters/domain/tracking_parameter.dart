enum TrackingParameterKind { scale, number, boolean, choice }

extension TrackingParameterKindX on TrackingParameterKind {
  String get wireName => switch (this) {
        TrackingParameterKind.scale => 'scale',
        TrackingParameterKind.number => 'number',
        TrackingParameterKind.boolean => 'boolean',
        TrackingParameterKind.choice => 'choice',
      };

  String get label => switch (this) {
        TrackingParameterKind.scale => 'Шкала',
        TrackingParameterKind.number => 'Число',
        TrackingParameterKind.boolean => 'Да / нет',
        TrackingParameterKind.choice => 'Один вариант',
      };

  static TrackingParameterKind parse(String value) {
    return TrackingParameterKind.values.firstWhere(
      (kind) => kind.wireName == value,
      orElse: () => throw FormatException(
        'Неизвестный тип параметра: $value',
      ),
    );
  }
}

class TrackingOption {
  const TrackingOption({required this.id, required this.label});

  final String id;
  final String label;

  Map<String, Object?> toJson() => {'id': id, 'label': label};

  factory TrackingOption.fromJson(Map<String, Object?> json) {
    final id = (json['id'] as String? ?? '').trim();
    final label = (json['label'] as String? ?? '').trim();
    if (id.isEmpty || label.isEmpty) {
      throw const FormatException('У варианта должны быть id и название');
    }
    return TrackingOption(id: id, label: label);
  }
}

class TrackingParameter {
  const TrackingParameter({
    required this.id,
    required this.name,
    required this.kind,
    required this.position,
    required this.active,
    required this.version,
    required this.min,
    required this.max,
    required this.step,
    required this.defaultValue,
    required this.unit,
    required this.minLabel,
    required this.maxLabel,
    required this.options,
  });

  final String id;
  final String name;
  final TrackingParameterKind kind;
  final int position;
  final bool active;
  final int version;
  final double min;
  final double max;
  final double step;
  final Object? defaultValue;
  final String unit;
  final String minLabel;
  final String maxLabel;
  final List<TrackingOption> options;

  static List<TrackingParameter> starterSet() {
    return [
      _scale(
        id: 'mood',
        name: 'Настроение',
        position: 0,
        min: -5,
        max: 5,
        defaultValue: 0,
        minLabel: 'спад',
        maxLabel: 'подъём',
      ),
      _scale(
        id: 'energy',
        name: 'Энергия',
        position: 1,
        defaultValue: 5,
      ),
      _scale(
        id: 'anxiety',
        name: 'Тревога',
        position: 2,
        defaultValue: 0,
      ),
      _scale(
        id: 'irritability',
        name: 'Раздражительность',
        position: 3,
        defaultValue: 0,
      ),
      const TrackingParameter(
        id: 'sleep_hours',
        name: 'Сон',
        kind: TrackingParameterKind.number,
        position: 4,
        active: true,
        version: 1,
        min: 0,
        max: 24,
        step: 0.5,
        defaultValue: 7,
        unit: 'ч',
        minLabel: '',
        maxLabel: '',
        options: [],
      ),
      _scale(
        id: 'social_load',
        name: 'Социальная нагрузка',
        position: 5,
        defaultValue: 0,
      ),
      _scale(
        id: 'sensory_load',
        name: 'Сенсорная нагрузка',
        position: 6,
        defaultValue: 0,
      ),
    ];
  }

  static TrackingParameter _scale({
    required String id,
    required String name,
    required int position,
    double min = 0,
    double max = 10,
    double defaultValue = 0,
    String minLabel = '',
    String maxLabel = '',
  }) {
    return TrackingParameter(
      id: id,
      name: name,
      kind: TrackingParameterKind.scale,
      position: position,
      active: true,
      version: 1,
      min: min,
      max: max,
      step: 1,
      defaultValue: defaultValue,
      unit: '',
      minLabel: minLabel,
      maxLabel: maxLabel,
      options: const [],
    );
  }

  int get divisions {
    if (kind != TrackingParameterKind.scale || step <= 0) return 1;
    return ((max - min) / step).round().clamp(1, 1000);
  }

  String formatValue(Object? value) {
    if (value == null) return '—';
    return switch (kind) {
      TrackingParameterKind.scale ||
      TrackingParameterKind.number =>
        value is num
            ? '${_formatNumber(value.toDouble())}'
                '${unit.isEmpty ? '' : ' $unit'}'
            : '—',
      TrackingParameterKind.boolean => value == true ? 'Да' : 'Нет',
      TrackingParameterKind.choice => options
              .where((option) => option.id == value)
              .map((option) => option.label)
              .firstOrNull ??
          '—',
    };
  }

  Object normalizedDefaultValue() {
    return switch (kind) {
      TrackingParameterKind.scale ||
      TrackingParameterKind.number =>
        ((defaultValue as num?)?.toDouble() ?? min).clamp(min, max),
      TrackingParameterKind.boolean => defaultValue == true,
      TrackingParameterKind.choice =>
        options.any((option) => option.id == defaultValue)
            ? defaultValue!
            : options.first.id,
    };
  }

  void validate() {
    if (id.trim().isEmpty) {
      throw const FormatException('У параметра отсутствует id');
    }
    if (!RegExp(r'^[a-zA-Z0-9_.-]{1,80}$').hasMatch(id)) {
      throw FormatException('Некорректный id параметра «$name»');
    }
    if (name.trim().isEmpty) {
      throw const FormatException('У параметра отсутствует название');
    }
    if (name.trim().length > 60) {
      throw const FormatException('Название длиннее 60 символов');
    }

    if (kind == TrackingParameterKind.scale ||
        kind == TrackingParameterKind.number) {
      if (!min.isFinite || !max.isFinite || !step.isFinite) {
        throw FormatException('Некорректный диапазон «$name»');
      }
      if (max <= min || step <= 0 || step > max - min) {
        throw FormatException('Некорректный диапазон «$name»');
      }
      if (defaultValue is! num ||
          (defaultValue! as num) < min ||
          (defaultValue! as num) > max) {
        throw FormatException(
          'Значение по умолчанию «$name» должно входить в диапазон',
        );
      }
      if (kind == TrackingParameterKind.scale && divisions > 100) {
        throw FormatException(
          'Для шкалы «$name» допустимо не больше 100 шагов',
        );
      }
    }

    if (kind == TrackingParameterKind.choice) {
      if (options.length < 2 || options.length > 8) {
        throw FormatException(
          'Для «$name» нужно указать от 2 до 8 вариантов',
        );
      }
      final ids = options.map((option) => option.id).toSet();
      final labels = options.map((option) => option.label.trim()).toSet();
      if (options.any(
            (option) => option.id.trim().isEmpty || option.label.trim().isEmpty,
          ) ||
          ids.length != options.length ||
          labels.length != options.length) {
        throw FormatException('Варианты «$name» должны быть уникальными');
      }
      if (!options.any((option) => option.id == defaultValue)) {
        throw FormatException(
          'У «$name» отсутствует вариант по умолчанию',
        );
      }
    }

    if (kind == TrackingParameterKind.boolean && defaultValue is! bool) {
      throw FormatException(
        'Значение по умолчанию «$name» должно быть Да или Нет',
      );
    }
  }

  TrackingParameter copyWith({
    String? id,
    String? name,
    TrackingParameterKind? kind,
    int? position,
    bool? active,
    int? version,
    double? min,
    double? max,
    double? step,
    Object? defaultValue,
    String? unit,
    String? minLabel,
    String? maxLabel,
    List<TrackingOption>? options,
  }) {
    return TrackingParameter(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      position: position ?? this.position,
      active: active ?? this.active,
      version: version ?? this.version,
      min: min ?? this.min,
      max: max ?? this.max,
      step: step ?? this.step,
      defaultValue: defaultValue ?? this.defaultValue,
      unit: unit ?? this.unit,
      minLabel: minLabel ?? this.minLabel,
      maxLabel: maxLabel ?? this.maxLabel,
      options: options ?? this.options,
    );
  }

  Map<String, Object?> toConfigJson() {
    return {
      'min': min,
      'max': max,
      'step': step,
      'default': defaultValue,
      'unit': unit,
      'min_label': minLabel,
      'max_label': maxLabel,
      'options': options.map((option) => option.toJson()).toList(),
    };
  }

  Map<String, Object?> toExportJson() {
    return {
      'id': id,
      'name': name,
      'kind': kind.wireName,
      'position': position,
      'active': active,
      ...toConfigJson(),
    };
  }

  factory TrackingParameter.fromStorage({
    required Map<String, Object?> row,
    required Map<String, Object?> config,
  }) {
    return TrackingParameter(
      id: row['id']! as String,
      name: row['name']! as String,
      kind: TrackingParameterKindX.parse(row['kind']! as String),
      position: row['position']! as int,
      active: row['active'] == 1,
      version: row['current_version']! as int,
      min: (config['min'] as num? ?? 0).toDouble(),
      max: (config['max'] as num? ?? 10).toDouble(),
      step: (config['step'] as num? ?? 1).toDouble(),
      defaultValue: config['default'],
      unit: config['unit'] as String? ?? '',
      minLabel: config['min_label'] as String? ?? '',
      maxLabel: config['max_label'] as String? ?? '',
      options: _parseOptions(config['options']),
    );
  }

  factory TrackingParameter.fromExportJson(
    Map<String, Object?> json, {
    required int fallbackPosition,
  }) {
    final parameter = TrackingParameter(
      id: (json['id'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? '').trim(),
      kind: TrackingParameterKindX.parse(json['kind'] as String? ?? ''),
      position: (json['position'] as num?)?.toInt() ?? fallbackPosition,
      active: json['active'] as bool? ?? true,
      version: 1,
      min: (json['min'] as num? ?? 0).toDouble(),
      max: (json['max'] as num? ?? 10).toDouble(),
      step: (json['step'] as num? ?? 1).toDouble(),
      defaultValue: json['default'],
      unit: json['unit'] as String? ?? '',
      minLabel: json['min_label'] as String? ?? '',
      maxLabel: json['max_label'] as String? ?? '',
      options: _parseOptions(json['options']),
    );
    parameter.validate();
    return parameter;
  }

  static List<TrackingOption> _parseOptions(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .map(
          (option) => TrackingOption.fromJson(
            Map<String, Object?>.from(option as Map),
          ),
        )
        .toList();
  }

  static String _formatNumber(double value) {
    return value == value.roundToDouble()
        ? value.round().toString()
        : value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
  }
}
