import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_log/features/daily/domain/daily_entry.dart';
import 'package:state_log/features/daily/presentation/daily_entry_form.dart';
import 'package:state_log/features/parameters/data/tracking_parameter_repository.dart';
import 'package:state_log/features/parameters/domain/tracking_parameter.dart';
import 'package:state_log/shared/widgets/metric_slider.dart';

void main() {
  testWidgets('MetricSlider renders label and value', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MetricSlider(
            label: 'Энергия',
            value: 5,
            min: 0,
            max: 10,
            divisions: 10,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Энергия'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
  });

  testWidgets('daily check-in renders one flat parameter list', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          trackingParametersProvider.overrideWith(
            (ref) async => TrackingParameter.starterSet(),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: DailyEntryForm(
              initial: DailyEntry.emptyFor(DateTime(2026, 6, 28)),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Настроение'), findsOneWidget);
    expect(find.text('Энергия'), findsOneWidget);
    expect(find.text('Сон'), findsOneWidget);
    expect(find.text('Основное'), findsNothing);
    expect(find.byType(ExpansionTile), findsNothing);
  });

  testWidgets('changed parameter type falls back without crashing', (
    tester,
  ) async {
    const parameter = TrackingParameter(
      id: 'day_type',
      name: 'Тип дня',
      kind: TrackingParameterKind.choice,
      position: 0,
      active: true,
      version: 2,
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
    );
    final entry = DailyEntry.emptyFor(
      DateTime(2026, 6, 28),
    ).copyWith(parameterValues: {'day_type': 7});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          trackingParametersProvider.overrideWith(
            (ref) async => const [parameter],
          ),
        ],
        child: MaterialApp(
          home: Scaffold(body: DailyEntryForm(initial: entry)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Тип дня'), findsOneWidget);
    expect(find.text('Работа'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
