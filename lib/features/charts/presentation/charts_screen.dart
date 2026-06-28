import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/empty_state.dart';
import '../../daily/data/daily_repository.dart';
import '../../parameters/data/tracking_parameter_repository.dart';
import '../../parameters/domain/tracking_parameter.dart';

class ChartsScreen extends ConsumerWidget {
  const ChartsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(dailyEntriesProvider);
    final parameters = ref.watch(trackingParametersProvider);

    if (entries.isLoading || parameters.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (entries.hasError) {
      return Center(
        child: Text('Не удалось открыть графики: ${entries.error}'),
      );
    }
    if (parameters.hasError) {
      return Center(
        child: Text('Не удалось открыть параметры: ${parameters.error}'),
      );
    }

    final chronological = entries.requireValue.reversed.toList();
    final chartData = <_ParameterSeries>[];
    for (final parameter in parameters.requireValue.where(
      (parameter) =>
          parameter.active &&
          (parameter.kind == TrackingParameterKind.scale ||
              parameter.kind == TrackingParameterKind.number),
    )) {
      final values = chronological
          .map((entry) => entry.parameterValues[parameter.id])
          .whereType<num>()
          .map((value) => value.toDouble())
          .toList();
      if (values.length >= 2) {
        chartData.add(_ParameterSeries(parameter: parameter, values: values));
      }
    }

    if (chartData.isEmpty) {
      return const EmptyState(
        icon: Icons.show_chart,
        title: 'Нужно хотя бы 2 значения',
        message: 'Графики появятся после нескольких ежедневных записей.',
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Text('Графики', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Динамика активных числовых параметров.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        for (final data in chartData)
          _MetricChart(
            title: data.parameter.name,
            unit: data.parameter.unit,
            minY: data.parameter.min,
            maxY: data.parameter.max,
            values: data.values,
          ),
      ],
    );
  }
}

class _ParameterSeries {
  const _ParameterSeries({required this.parameter, required this.values});

  final TrackingParameter parameter;
  final List<double> values;
}

class _MetricChart extends StatelessWidget {
  const _MetricChart({
    required this.title,
    required this.unit,
    required this.values,
    required this.minY,
    required this.maxY,
  });

  final String title;
  final String unit;
  final List<double> values;
  final double minY;
  final double maxY;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final spots = [
      for (var index = 0; index < values.length; index++)
        FlSpot(index.toDouble(), values[index]),
    ];
    final interval = (maxY - minY) / 2;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              unit.isEmpty ? title : '$title, $unit',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 160,
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: (values.length - 1).toDouble(),
                  minY: minY,
                  maxY: maxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: colorScheme.outlineVariant,
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 38,
                        interval: interval,
                        getTitlesWidget: (value, meta) => Text(
                          _number(value),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      barWidth: 3,
                      color: colorScheme.primary,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        color: colorScheme.primary.withValues(alpha: 0.12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _number(double value) {
    return value == value.roundToDouble()
        ? value.round().toString()
        : value.toStringAsFixed(1);
  }
}
