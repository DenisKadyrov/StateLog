import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
