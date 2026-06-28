import 'package:flutter_test/flutter_test.dart';
import 'package:state_log/core/export/parameter_config_service.dart';
import 'package:state_log/features/parameters/domain/tracking_parameter.dart';

void main() {
  test('parameter configuration survives JSON round trip', () {
    final source = [
      ...TrackingParameter.starterSet(),
      const TrackingParameter(
        id: 'day_type',
        name: 'Тип дня',
        kind: TrackingParameterKind.choice,
        position: 7,
        active: true,
        version: 1,
        min: 0,
        max: 1,
        step: 1,
        defaultValue: 'work',
        unit: '',
        minLabel: '',
        maxLabel: '',
        options: [
          TrackingOption(id: 'work', label: 'Работа'),
          TrackingOption(id: 'rest', label: 'Отдых'),
        ],
      ),
    ];

    final decoded = ParameterConfigService.decode(
      ParameterConfigService.encode(source),
    );

    expect(decoded, hasLength(8));
    expect(decoded.first.id, 'mood');
    expect(decoded.last.kind, TrackingParameterKind.choice);
    expect(decoded.last.options.last.label, 'Отдых');
  });

  test('configuration rejects a numeric default outside its range', () {
    const invalid = '''
      {
        "schema_version": 1,
        "type": "statelog_parameter_config",
        "parameters": [
          {
            "id": "energy",
            "name": "Энергия",
            "kind": "scale",
            "position": 0,
            "active": true,
            "min": 0,
            "max": 10,
            "step": 1,
            "default": 12
          }
        ]
      }
    ''';

    expect(
      () => ParameterConfigService.decode(invalid),
      throwsA(isA<FormatException>()),
    );
  });
}
