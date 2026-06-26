import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/time/date_formats.dart';
import '../data/daily_repository.dart';
import 'daily_entry_form.dart';

class DayEntryScreen extends ConsumerWidget {
  const DayEntryScreen({required this.date, super.key});

  final DateTime date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(dailyEntryForDateProvider(_dateOnly(date)));

    return entry.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) =>
          Center(child: Text('Не удалось открыть запись: $error')),
      data: (entry) => DailyEntryForm(
        key: ValueKey('${entry.id}_${entry.updatedAt.toIso8601String()}'),
        initial: entry,
        title: fullDayFormat.format(entry.date),
        subtitle: 'Можно заполнить или отредактировать этот день постфактум.',
      ),
    );
  }

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}
