import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/export/export_service.dart';
import '../../../shared/widgets/empty_state.dart';
import '../application/report_controller.dart';
import '../domain/period_report.dart';

class ReportScreen extends ConsumerWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(periodReportProvider);
    final range = ref.watch(reportRangeProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Text('Отчёт', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Сводка без диагнозов и оценок вероятности.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        SegmentedButton<ReportRange>(
          segments: [
            for (final value in ReportRange.values)
              ButtonSegment(value: value, label: Text(reportRangeLabel(value))),
          ],
          selected: {range},
          onSelectionChanged: (values) =>
              ref.read(reportRangeProvider.notifier).state = values.first,
        ),
        const SizedBox(height: 16),
        report.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Text('Не удалось собрать отчёт: $error'),
          data: (report) {
            if (report.entryCount == 0) {
              return const SizedBox(
                height: 360,
                child: EmptyState(
                  icon: Icons.summarize_outlined,
                  title: 'Отчёт пока пустой',
                  message: 'Сохрани ежедневные записи, чтобы увидеть summary.',
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ReportSummary(report: report),
                const SizedBox(height: 12),
                _ExportActions(report: report),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ReportSummary extends StatelessWidget {
  const _ReportSummary({required this.report});

  final PeriodReport report;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              reportPeriodLabel(report),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 14),
            _ReportRow(label: 'Записей', value: '${report.entryCount}'),
            _ReportRow(label: 'Событий', value: '${report.eventCount}'),
            if (report.parameterAverages.isEmpty) ...[
              _ReportRow(
                label: 'Средний сон',
                value: '${report.averageSleep.toStringAsFixed(1)} ч',
              ),
              _ReportRow(
                label: 'Среднее настроение',
                value: report.averageMood.toStringAsFixed(1),
              ),
              _ReportRow(
                label: 'Средняя энергия',
                value: report.averageEnergy.toStringAsFixed(1),
              ),
            ] else
              for (final summary in report.parameterAverages)
                _ReportRow(
                  label: 'Среднее · ${summary.name}',
                  value: '${summary.average.toStringAsFixed(1)}'
                      '${summary.unit.isEmpty ? '' : ' ${summary.unit}'}',
                ),
            if (report.activeParameterIds.contains('anxiety'))
              _ReportRow(
                label: 'Дней с тревогой >= 7',
                value: '${report.highAnxietyDays}',
              ),
            if (report.activeParameterIds.contains('energy') &&
                report.activeParameterIds.contains('sleep_hours'))
              _ReportRow(
                label: 'Энергия >= 8 и сон < 6 ч',
                value: '${report.highEnergyLowSleepDays}',
              ),
            if (report.activeParameterIds.contains('social_load') ||
                report.activeParameterIds.contains('sensory_load'))
              _ReportRow(
                label: 'Дней с перегрузкой',
                value: '${report.overloadDays}',
              ),
            if (report.activeParameterIds.contains('energy') &&
                report.activeParameterIds.contains('sleep_hours') &&
                report.activeParameterIds.contains('irritability'))
              _ReportRow(
                label: 'Периоды для обсуждения',
                value: '${report.possibleHypomaniaDays}',
              ),
            if (report.frequentTags.isNotEmpty)
              _ReportRow(
                label: 'Частые теги',
                value: report.frequentTags.join(', '),
              ),
            if (report.triggerHints.isNotEmpty)
              _ReportRow(
                label: 'Повторяющиеся триггеры',
                value: report.triggerHints.join(', '),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExportActions extends ConsumerStatefulWidget {
  const _ExportActions({required this.report});

  final PeriodReport report;

  @override
  ConsumerState<_ExportActions> createState() => _ExportActionsState();
}

class _ExportActionsState extends ConsumerState<_ExportActions> {
  bool exporting = false;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Экспорт', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: exporting ? null : () => _export(json: true),
              icon: const Icon(Icons.data_object),
              label: const Text('JSON'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: exporting ? null : () => _export(json: false),
              icon: const Icon(Icons.table_chart_outlined),
              label: const Text('CSV'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _export({required bool json}) async {
    setState(() => exporting = true);
    final service = ref.read(exportServiceProvider);
    if (json) {
      await service.shareJson(
        from: widget.report.from,
        to: widget.report.to,
        report: widget.report,
      );
    } else {
      await service.shareCsv(from: widget.report.from, to: widget.report.to);
    }
    if (!mounted) return;
    setState(() => exporting = false);
  }
}
