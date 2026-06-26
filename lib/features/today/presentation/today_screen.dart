import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../daily/data/daily_repository.dart';
import '../../daily/presentation/daily_entry_form.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(todayEntryProvider);

    return entry.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) =>
          Center(child: Text('Не удалось открыть запись: $error')),
      data: (entry) => DailyEntryForm(
        key: ValueKey('${entry.id}_${entry.updatedAt.toIso8601String()}'),
        initial: entry,
        title: 'Сегодня',
      ),
    );
  }
}
