import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/time/date_formats.dart';
import '../../daily/data/daily_repository.dart';
import '../../events/data/event_repository.dart';
import '../../parameters/data/tracking_parameter_repository.dart';
import '../domain/period_report.dart';

enum ReportRange { week, month, all }

final reportRangeProvider = StateProvider<ReportRange>(
  (ref) => ReportRange.week,
);

final periodReportProvider = FutureProvider<PeriodReport>((ref) async {
  final range = ref.watch(reportRangeProvider);
  final dailyRepository = ref.watch(dailyRepositoryProvider);
  final eventRepository = ref.watch(eventRepositoryProvider);
  final parameterRepository = ref.watch(trackingParameterRepositoryProvider);
  final now = DateTime.now();
  final to = DateTime(now.year, now.month, now.day, 23, 59, 59);
  final from = switch (range) {
    ReportRange.week => to.subtract(const Duration(days: 6)),
    ReportRange.month => to.subtract(const Duration(days: 29)),
    ReportRange.all => DateTime(1970),
  };

  final entries = await dailyRepository.listEntries(from: from, to: to);
  final events = await eventRepository.listEvents(from: from, to: to);
  final parameters = await parameterRepository.list();

  return PeriodReport.fromData(
    from: range == ReportRange.all && entries.isNotEmpty
        ? entries.last.date
        : from,
    to: to,
    entries: entries,
    events: events,
    parameters: parameters.where((parameter) => parameter.active).toList(),
  );
});

String reportRangeLabel(ReportRange range) {
  return switch (range) {
    ReportRange.week => '7 дней',
    ReportRange.month => '30 дней',
    ReportRange.all => 'Всё',
  };
}

String reportPeriodLabel(PeriodReport report) {
  return '${dayKeyFormat.format(report.from)} — ${dayKeyFormat.format(report.to)}';
}
