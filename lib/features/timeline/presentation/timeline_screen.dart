import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/time/date_formats.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../daily/data/daily_repository.dart';
import '../../daily/domain/daily_entry.dart';
import '../../events/data/event_repository.dart';

final timelineTagProvider = StateProvider<String?>((ref) => null);

class TimelineScreen extends ConsumerWidget {
  const TimelineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(dailyEntriesProvider);
    final events = ref.watch(eventsProvider);
    final selectedTag = ref.watch(timelineTagProvider);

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

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Text('Лента', style: Theme.of(context).textTheme.headlineSmall),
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
                          onSelected: (_) =>
                              ref.read(timelineTagProvider.notifier).state =
                                  tag,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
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
              for (final entry in filtered) _EntryTile(entry: entry),
          ],
        );
      },
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry});

  final DailyEntry entry;

  @override
  Widget build(BuildContext context) {
    final color = _stateColor(context, entry);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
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
    );
  }

  String _signed(int value) => value > 0 ? '+$value' : '$value';

  String _sleepLabel(double hours) =>
      hours.toStringAsFixed(hours % 1 == 0 ? 0 : 1);

  Color _stateColor(BuildContext context, DailyEntry entry) {
    final scheme = Theme.of(context).colorScheme;
    if (entry.safetyAttentionNeeded) return scheme.error;
    if (entry.possibleHypomaniaPattern) return Colors.deepOrange;
    if (entry.overloadScore >= 7 || entry.anxiety >= 7)
      return Colors.amber.shade700;
    if (entry.mood < -2) return Colors.indigo;
    if (entry.mood > 2) return Colors.teal;
    return scheme.primary;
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
