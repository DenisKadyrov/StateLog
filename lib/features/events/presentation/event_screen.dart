import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/reports/application/report_controller.dart';
import '../../../shared/widgets/metric_slider.dart';
import '../../events/data/event_repository.dart';
import '../../events/domain/life_event.dart';

class EventScreen extends ConsumerStatefulWidget {
  const EventScreen({super.key});

  @override
  ConsumerState<EventScreen> createState() => _EventScreenState();
}

class _EventScreenState extends ConsumerState<EventScreen> {
  late LifeEvent event;
  late TextEditingController triggerController;
  late TextEditingController reactionsController;
  late TextEditingController thoughtsController;
  late TextEditingController actionsController;
  late TextEditingController tagsController;
  late TextEditingController notesController;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    event = LifeEvent.empty();
    triggerController = TextEditingController();
    reactionsController = TextEditingController();
    thoughtsController = TextEditingController();
    actionsController = TextEditingController();
    tagsController = TextEditingController();
    notesController = TextEditingController();
  }

  @override
  void dispose() {
    triggerController.dispose();
    reactionsController.dispose();
    thoughtsController.dispose();
    actionsController.dispose();
    tagsController.dispose();
    notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Text('Событие', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Быстрая запись того, что выбилось из обычного дня.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final type in eventTypeLabels.entries)
              ChoiceChip(
                label: Text(type.value),
                selected: event.type == type.key,
                onSelected: (_) =>
                    setState(() => event = event.copyWith(type: type.key)),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                MetricSlider(
                  label: 'Интенсивность',
                  value: event.intensity.toDouble(),
                  min: 0,
                  max: 10,
                  divisions: 10,
                  onChanged: (value) => setState(
                    () => event = event.copyWith(intensity: value.round()),
                  ),
                ),
                MetricSlider(
                  label: 'Длительность',
                  value: event.durationMinutes.toDouble(),
                  min: 0,
                  max: 240,
                  divisions: 24,
                  formatValue: (value) => '${value.round()} мин',
                  onChanged: (value) => setState(
                    () =>
                        event = event.copyWith(durationMinutes: value.round()),
                  ),
                ),
                MetricSlider(
                  label: 'Восстановление',
                  value: event.recoveryMinutes.toDouble(),
                  min: 0,
                  max: 360,
                  divisions: 24,
                  formatValue: (value) => '${value.round()} мин',
                  onChanged: (value) => setState(
                    () =>
                        event = event.copyWith(recoveryMinutes: value.round()),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: triggerController,
          decoration: const InputDecoration(
            labelText: 'Триггер',
            hintText: 'шум, конфликт, дедлайн',
            prefixIcon: Icon(Icons.bolt_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: reactionsController,
          decoration: const InputDecoration(
            labelText: 'Реакции тела',
            hintText: 'напряжение, головная боль',
            prefixIcon: Icon(Icons.monitor_heart_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: thoughtsController,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Мысли',
            hintText: 'Опционально',
            prefixIcon: Icon(Icons.psychology_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: actionsController,
          decoration: const InputDecoration(
            labelText: 'Что помогло',
            hintText: 'ушёл в тихое место, наушники',
            prefixIcon: Icon(Icons.healing_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: tagsController,
          decoration: const InputDecoration(
            labelText: 'Теги',
            hintText: 'noise, crowd, fatigue',
            prefixIcon: Icon(Icons.sell_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: notesController,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Комментарий',
            hintText: 'Опционально',
            prefixIcon: Icon(Icons.notes_outlined),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: saving ? null : _save,
          icon: saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_outlined),
          label: Text(saving ? 'Сохраняю' : 'Сохранить событие'),
        ),
      ],
    );
  }

  Future<void> _save() async {
    setState(() => saving = true);
    final saved = event.copyWith(
      trigger: triggerController.text.trim(),
      bodyReactions: _parseList(reactionsController.text),
      thoughts: thoughtsController.text.trim(),
      actions: _parseList(actionsController.text),
      tags: _parseList(tagsController.text),
      notes: notesController.text.trim(),
    );

    await ref.read(eventRepositoryProvider).upsert(saved);
    ref.invalidate(eventsProvider);
    ref.invalidate(periodReportProvider);

    if (!mounted) return;
    setState(() {
      event = LifeEvent.empty();
      saving = false;
      triggerController.clear();
      reactionsController.clear();
      thoughtsController.clear();
      actionsController.clear();
      tagsController.clear();
      notesController.clear();
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Событие сохранено')));
  }

  List<String> _parseList(String text) {
    return text
        .split(',')
        .map((item) => item.trim().toLowerCase())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList();
  }
}
