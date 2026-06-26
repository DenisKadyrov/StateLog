import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/time/date_formats.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../daily/data/daily_repository.dart';
import '../../daily/domain/daily_entry.dart';
import '../../events/data/event_repository.dart';

final timelineTagProvider = StateProvider<String?>((ref) => null);
final timelineMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month);
});

class TimelineScreen extends ConsumerWidget {
  const TimelineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(dailyEntriesProvider);
    final events = ref.watch(eventsProvider);
    final selectedTag = ref.watch(timelineTagProvider);
    final visibleMonth = ref.watch(timelineMonthProvider);

    return entries.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) =>
          Center(child: Text('Не удалось открыть ленту: $error')),
      data: (entries) {
        final allTags = entries.expand((entry) => entry.tags).toSet().toList()
          ..sort();
        final filtered = selectedTag == null
            ? entries
            : entries
                .where((entry) => entry.tags.contains(selectedTag))
                .toList();
        final entriesByDate = {
          for (final entry in entries) dayKey(entry.date): entry,
        };

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Text('Календарь', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            events.maybeWhen(
              data: (events) => Text(
                'Дней: ${entries.length}, событий: ${events.length}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              orElse: () => Text(
                'Дней: ${entries.length}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            const SizedBox(height: 16),
            _MonthCalendar(
              month: visibleMonth,
              entriesByDate: entriesByDate,
              onPrevious: () =>
                  ref.read(timelineMonthProvider.notifier).state = DateTime(
                visibleMonth.year,
                visibleMonth.month - 1,
              ),
              onNext: () =>
                  ref.read(timelineMonthProvider.notifier).state = DateTime(
                visibleMonth.year,
                visibleMonth.month + 1,
              ),
              onSelectDate: (date) => context.go('/day/${dayKey(date)}'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _pickDate(context),
              icon: const Icon(Icons.edit_calendar_outlined),
              label: const Text('Заполнить другую дату'),
            ),
            if (allTags.isNotEmpty) ...[
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: const Text('Все'),
                        selected: selectedTag == null,
                        onSelected: (_) =>
                            ref.read(timelineTagProvider.notifier).state = null,
                      ),
                    ),
                    for (final tag in allTags)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(tag),
                          selected: selectedTag == tag,
                          onSelected: (_) => ref
                              .read(timelineTagProvider.notifier)
                              .state = tag,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text('Лента', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            if (filtered.isEmpty)
              const SizedBox(
                height: 360,
                child: EmptyState(
                  icon: Icons.view_timeline_outlined,
                  title: 'Записей пока нет',
                  message:
                      'После первого check-in здесь появятся дни и паттерны.',
                ),
              )
            else
              for (final entry in filtered)
                _EntryTile(
                  entry: entry,
                  onTap: () => context.go('/day/${dayKey(entry.date)}'),
                ),
          ],
        );
      },
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 2),
    );

    if (picked == null || !context.mounted) return;
    context.go('/day/${dayKey(picked)}');
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, required this.onTap});

  final DailyEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = entryStateColor(context, entry);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 6,
                height: 82,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            fullDayFormat.format(entry.date),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        Text(
                          _signed(entry.mood),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      children: [
                        _MiniMetric(
                          icon: Icons.bolt_outlined,
                          text: 'энергия ${entry.energy}',
                        ),
                        _MiniMetric(
                          icon: Icons.bedtime_outlined,
                          text: '${_sleepLabel(entry.sleepHours)} ч',
                        ),
                        _MiniMetric(
                          icon: Icons.air_outlined,
                          text: 'тревога ${entry.anxiety}',
                        ),
                        _MiniMetric(
                          icon: Icons.volume_up_outlined,
                          text: 'сенс. ${entry.sensoryLoad}',
                        ),
                      ],
                    ),
                    if (entry.possibleHypomaniaPattern ||
                        entry.overloadScore >= 7 ||
                        entry.safetyAttentionNeeded) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (entry.possibleHypomaniaPattern)
                            const _Flag(label: 'показать специалисту'),
                          if (entry.overloadScore >= 7)
                            const _Flag(label: 'перегрузка'),
                          if (entry.safetyAttentionNeeded)
                            const _Flag(label: 'safety'),
                        ],
                      ),
                    ],
                    if (entry.tags.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        entry.tags.join(' · '),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _signed(int value) => value > 0 ? '+$value' : '$value';

  String _sleepLabel(double hours) =>
      hours.toStringAsFixed(hours % 1 == 0 ? 0 : 1);
}

Color entryStateColor(BuildContext context, DailyEntry entry) {
  final scheme = Theme.of(context).colorScheme;
  if (entry.safetyAttentionNeeded) return scheme.error;
  if (entry.possibleHypomaniaPattern) return Colors.deepOrange;
  if (entry.overloadScore >= 7 || entry.anxiety >= 7) {
    return Colors.amber.shade700;
  }
  if (entry.mood < -2) return Colors.indigo;
  if (entry.mood > 2) return Colors.teal;
  return scheme.primary;
}

class _MonthCalendar extends StatelessWidget {
  const _MonthCalendar({
    required this.month,
    required this.entriesByDate,
    required this.onPrevious,
    required this.onNext,
    required this.onSelectDate,
  });

  final DateTime month;
  final Map<String, DailyEntry> entriesByDate;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<DateTime> onSelectDate;

  @override
  Widget build(BuildContext context) {
    final firstDay = DateTime(month.year, month.month);
    final daysBefore = firstDay.weekday - 1;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final cells = daysBefore + daysInMonth;
    final rowCount = (cells / 7).ceil();

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Предыдущий месяц',
                  onPressed: onPrevious,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    DateFormat('LLLL yyyy').format(month),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Следующий месяц',
                  onPressed: onNext,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const _WeekdayHeader(),
            const SizedBox(height: 6),
            for (var row = 0; row < rowCount; row++)
              Row(
                children: [
                  for (var column = 0; column < 7; column++)
                    Expanded(
                      child: _CalendarCell(
                        date: _dateForCell(firstDay, row, column, daysBefore),
                        entry: _entryForCell(firstDay, row, column, daysBefore),
                        onTap: onSelectDate,
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  DateTime? _dateForCell(
    DateTime firstDay,
    int row,
    int column,
    int daysBefore,
  ) {
    final day = row * 7 + column - daysBefore + 1;
    final daysInMonth = DateTime(firstDay.year, firstDay.month + 1, 0).day;
    if (day < 1 || day > daysInMonth) return null;
    return DateTime(firstDay.year, firstDay.month, day);
  }

  DailyEntry? _entryForCell(
    DateTime firstDay,
    int row,
    int column,
    int daysBefore,
  ) {
    final date = _dateForCell(firstDay, row, column, daysBefore);
    if (date == null) return null;
    return entriesByDate[dayKey(date)];
  }
}

class _WeekdayHeader extends StatelessWidget {
  const _WeekdayHeader();

  @override
  Widget build(BuildContext context) {
    const labels = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
    return Row(
      children: [
        for (final label in labels)
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
      ],
    );
  }
}

class _CalendarCell extends StatelessWidget {
  const _CalendarCell({
    required this.date,
    required this.entry,
    required this.onTap,
  });

  final DateTime? date;
  final DailyEntry? entry;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final date = this.date;
    if (date == null) {
      return const SizedBox(height: 44);
    }

    final now = DateTime.now();
    final isToday =
        now.year == date.year && now.month == date.month && now.day == date.day;
    final entry = this.entry;
    final scheme = Theme.of(context).colorScheme;
    final markColor =
        entry == null ? scheme.outlineVariant : entryStateColor(context, entry);

    return Padding(
      padding: const EdgeInsets.all(2),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => onTap(date),
        child: SizedBox(
          height: 44,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: isToday ? Border.all(color: scheme.primary) : null,
              color: entry == null ? null : markColor.withValues(alpha: 0.12),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  '${date.day}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight:
                            entry == null ? FontWeight.normal : FontWeight.w700,
                      ),
                ),
                Positioned(
                  bottom: 5,
                  child: Container(
                    width: entry == null ? 4 : 6,
                    height: entry == null ? 4 : 6,
                    decoration: BoxDecoration(
                      color: markColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15),
        const SizedBox(width: 4),
        Text(text, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _Flag extends StatelessWidget {
  const _Flag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(label, style: Theme.of(context).textTheme.labelSmall),
      ),
    );
  }
}
