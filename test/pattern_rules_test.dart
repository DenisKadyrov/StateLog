import 'package:flutter_test/flutter_test.dart';
import 'package:state_log/features/daily/domain/daily_entry.dart';
import 'package:state_log/features/events/domain/life_event.dart';
import 'package:state_log/features/parameters/domain/tracking_parameter.dart';
import 'package:state_log/features/reports/domain/period_report.dart';

void main() {
  test(
    'possible hypomania pattern is highlighted without diagnosis wording',
    () {
      final entry = DailyEntry.emptyFor(
        DateTime(2026, 6, 26),
      ).copyWith(sleepHours: 5.5, energy: 8, hypomania: {'elevated_mood': 7});

      expect(entry.possibleHypomaniaPattern, isTrue);
    },
  );

  test('period report counts high anxiety and overload days', () {
    final first = DailyEntry.emptyFor(DateTime(2026, 6, 25)).copyWith(
      anxiety: 8,
      sensoryLoad: 8,
      socialLoad: 8,
      tags: ['work', 'noise'],
    );
    final second = DailyEntry.emptyFor(
      DateTime(2026, 6, 26),
    ).copyWith(sleepHours: 5, energy: 9, irritability: 7, tags: ['work']);
    final event = LifeEvent.empty().copyWith(trigger: 'noise', tags: ['noise']);

    final report = PeriodReport.fromData(
      from: DateTime(2026, 6, 25),
      to: DateTime(2026, 6, 26),
      entries: [first, second],
      events: [event],
    );

    expect(report.highAnxietyDays, 1);
    expect(report.overloadDays, 1);
    expect(report.highEnergyLowSleepDays, 1);
    expect(report.possibleHypomaniaDays, 1);
    expect(report.frequentTags.first, 'work');
  });

  test('period report averages configured numeric parameters', () {
    final energy = TrackingParameter.starterSet().firstWhere(
      (parameter) => parameter.id == 'energy',
    );
    final first = DailyEntry.emptyFor(
      DateTime(2026, 6, 25),
    ).copyWith(parameterValues: {'energy': 4});
    final second = DailyEntry.emptyFor(
      DateTime(2026, 6, 26),
    ).copyWith(parameterValues: {'energy': 8});

    final report = PeriodReport.fromData(
      from: first.date,
      to: second.date,
      entries: [first, second],
      events: const [],
      parameters: [energy],
    );

    expect(report.parameterAverages.single.average, 6);
    expect(report.parameterAverages.single.count, 2);
  });
}
