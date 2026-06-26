import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/empty_state.dart';
import '../../daily/data/daily_repository.dart';
import '../../daily/domain/daily_entry.dart';

class ChartsScreen extends ConsumerWidget {
  const ChartsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(dailyEntriesProvider);

    return entries.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) =>
          Center(child: Text('Не удалось открыть графики: $error')),
      data: (entries) {
        if (entries.length < 2) {
          return const EmptyState(
            icon: Icons.show_chart,
            title: 'Нужно хотя бы 2 дня',
            message: 'Графики появятся после нескольких ежедневных записей.',
          );
        }

        final chronological = entries.reversed.toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Text('Графики', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(
              'Динамика за сохранённые дни.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            _MetricChart(
              title: 'Настроение',
              minY: -5,
              maxY: 5,
              entries: chronological,
              valueOf: (entry) => entry.mood.toDouble(),
            ),
            _MetricChart(
              title: 'Сон',
              minY: 0,
              maxY: 14,
              entries: chronological,
              valueOf: (entry) => entry.sleepHours,
            ),
            _MetricChart(
              title: 'Энергия',
              entries: chronological,
              valueOf: (entry) => entry.energy.toDouble(),
            ),
            _MetricChart(
              title: 'Тревога',
              entries: chronological,
              valueOf: (entry) => entry.anxiety.toDouble(),
            ),
            _MetricChart(
              title: 'Раздражительность',
              entries: chronological,
              valueOf: (entry) => entry.irritability.toDouble(),
            ),
            _MetricChart(
              title: 'Социальная нагрузка',
              entries: chronological,
              valueOf: (entry) => entry.socialLoad.toDouble(),
            ),
            _MetricChart(
              title: 'Сенсорная нагрузка',
              entries: chronological,
              valueOf: (entry) => entry.sensoryLoad.toDouble(),
            ),
          ],
        );
      },
    );
  }
}

class _MetricChart extends StatelessWidget {
  const _MetricChart({
    required this.title,
    required this.entries,
    required this.valueOf,
    this.minY = 0,
    this.maxY = 10,
  });

  final String title;
  final List<DailyEntry> entries;
  final double Function(DailyEntry entry) valueOf;
  final double minY;
  final double maxY;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final spots = [
      for (var index = 0; index < entries.length; index++)
        FlSpot(index.toDouble(), valueOf(entries[index])),
    ];

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            SizedBox(
              height: 160,
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: (entries.length - 1).toDouble(),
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
                        reservedSize: 30,
                        interval: title == 'Сон' ? 7 : 5,
                        getTitlesWidget: (value, meta) {
                          return Text(
                            value.round().toString(),
                            style: Theme.of(context).textTheme.labelSmall,
                          );
                        },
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
}
