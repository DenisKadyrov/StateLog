import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/safety_panel.dart';
import '../../../features/reports/application/report_controller.dart';
import '../../../shared/widgets/metric_slider.dart';
import '../../daily/data/daily_repository.dart';
import '../../daily/domain/daily_entry.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(todayEntryProvider);

    return entry.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) =>
          Center(child: Text('Не удалось открыть запись: $error')),
      data: (entry) => _TodayForm(
        key: ValueKey(entry.updatedAt.toIso8601String()),
        initial: entry,
      ),
    );
  }
}

class _TodayForm extends ConsumerStatefulWidget {
  const _TodayForm({required this.initial, super.key});

  final DailyEntry initial;

  @override
  ConsumerState<_TodayForm> createState() => _TodayFormState();
}

class _TodayFormState extends ConsumerState<_TodayForm> {
  late int mood;
  late int energy;
  late int anxiety;
  late int irritability;
  late int stress;
  late double sleepHours;
  late int sleepQuality;
  late int socialLoad;
  late int sensoryLoad;
  late int productivity;
  late int concentration;
  late int motivation;
  late int selfHarmThoughts;
  late Map<String, int> depression;
  late Map<String, int> hypomania;
  late Map<String, int> autismRelated;
  late TextEditingController notesController;
  late TextEditingController tagsController;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final entry = widget.initial;
    mood = entry.mood;
    energy = entry.energy;
    anxiety = entry.anxiety;
    irritability = entry.irritability;
    stress = entry.stress;
    sleepHours = entry.sleepHours;
    sleepQuality = entry.sleepQuality;
    socialLoad = entry.socialLoad;
    sensoryLoad = entry.sensoryLoad;
    productivity = entry.productivity;
    concentration = entry.concentration;
    motivation = entry.motivation;
    selfHarmThoughts = entry.selfHarmThoughts;
    depression = Map.of(entry.depression);
    hypomania = Map.of(entry.hypomania);
    autismRelated = Map.of(entry.autismRelated);
    notesController = TextEditingController(text: entry.notes);
    tagsController = TextEditingController(text: entry.tags.join(', '));
  }

  @override
  void dispose() {
    notesController.dispose();
    tagsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Сегодня',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            Icon(Icons.shield_outlined, color: colorScheme.primary),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '1-2 минуты: сон, состояние, нагрузка и короткий контекст.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        _Section(
          title: 'Основное',
          children: [
            MetricSlider(
              label: 'Настроение',
              value: mood.toDouble(),
              min: -5,
              max: 5,
              divisions: 10,
              onChanged: (value) => setState(() => mood = value.round()),
              formatValue: (value) => value.round() > 0
                  ? '+${value.round()}'
                  : value.round().toString(),
            ),
            _scale('Энергия', energy, (value) => energy = value),
            _scale('Тревога', anxiety, (value) => anxiety = value),
            _scale(
              'Раздражительность',
              irritability,
              (value) => irritability = value,
            ),
            _scale('Стресс', stress, (value) => stress = value),
            MetricSlider(
              label: 'Сон',
              value: sleepHours,
              min: 0,
              max: 14,
              divisions: 28,
              onChanged: (value) =>
                  setState(() => sleepHours = (value * 2).round() / 2),
              formatValue: (value) =>
                  '${value.toStringAsFixed(value % 1 == 0 ? 0 : 1)} ч',
            ),
            _scale(
              'Качество сна',
              sleepQuality,
              (value) => sleepQuality = value,
            ),
            _scale(
              'Социальная нагрузка',
              socialLoad,
              (value) => socialLoad = value,
            ),
            _scale(
              'Сенсорная нагрузка',
              sensoryLoad,
              (value) => sensoryLoad = value,
            ),
            _scale(
              'Продуктивность',
              productivity,
              (value) => productivity = value,
            ),
          ],
        ),
        _Section(
          title: 'Фокус и спад',
          initiallyExpanded: false,
          children: [
            _scale(
              'Концентрация',
              concentration,
              (value) => concentration = value,
            ),
            _scale('Мотивация', motivation, (value) => motivation = value),
            _mapScale('Потеря интереса', depression, 'loss_of_interest'),
            _mapScale('Усталость', depression, 'fatigue'),
            _mapScale('Самокритика/вина', depression, 'self_criticism'),
            _mapScale('Изменение аппетита', depression, 'appetite_change'),
          ],
        ),
        _Section(
          title: 'Подъём и импульсивность',
          initiallyExpanded: false,
          children: [
            _mapScale('Приподнятость', hypomania, 'elevated_mood'),
            _mapScale(
              'Меньше потребность во сне',
              hypomania,
              'reduced_need_for_sleep',
            ),
            _mapScale('Ускоренные мысли', hypomania, 'racing_thoughts'),
            _mapScale('Разговорчивость', hypomania, 'talkativeness'),
            _mapScale('Импульсивность', hypomania, 'impulsivity'),
            _mapScale(
              'Целенаправленная активность',
              hypomania,
              'increased_goal_directed_activity',
            ),
          ],
        ),
        _Section(
          title: 'Перегрузка',
          initiallyExpanded: false,
          children: [
            _mapScale(
              'Сенсорная перегрузка',
              autismRelated,
              'sensory_overload',
            ),
            _mapScale(
              'Социальное истощение',
              autismRelated,
              'social_exhaustion',
            ),
            _mapScale('Маскирование', autismRelated, 'masking_level'),
            _mapScale('Срыв рутины', autismRelated, 'routine_disruption'),
            _mapScale(
              'Сложно переключаться',
              autismRelated,
              'difficulty_switching_tasks',
            ),
            SwitchListTile(
              value: (autismRelated['shutdown'] ?? 0) == 1,
              onChanged: (value) =>
                  setState(() => autismRelated['shutdown'] = value ? 1 : 0),
              title: const Text('Shutdown'),
              contentPadding: EdgeInsets.zero,
            ),
            SwitchListTile(
              value: (autismRelated['meltdown'] ?? 0) == 1,
              onChanged: (value) =>
                  setState(() => autismRelated['meltdown'] = value ? 1 : 0),
              title: const Text('Meltdown'),
              contentPadding: EdgeInsets.zero,
            ),
          ],
        ),
        _Section(
          title: 'Safety',
          initiallyExpanded: false,
          children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('0')),
                ButtonSegment(value: 1, label: Text('1')),
                ButtonSegment(value: 2, label: Text('2')),
                ButtonSegment(value: 3, label: Text('3')),
              ],
              selected: {selfHarmThoughts},
              onSelectionChanged: (values) =>
                  setState(() => selfHarmThoughts = values.first),
            ),
            const SizedBox(height: 8),
            Text(
              '0 — нет, 1 — мимолётные мысли, 2 — навязчивые мысли, 3 — есть риск действия.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (selfHarmThoughts >= 2) ...[
              const SizedBox(height: 12),
              const SafetyPanel(),
            ],
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: tagsController,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Теги',
            hintText: 'work, noise, fatigue',
            prefixIcon: Icon(Icons.sell_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: notesController,
          minLines: 3,
          maxLines: 5,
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
          label: Text(saving ? 'Сохраняю' : 'Сохранить'),
        ),
      ],
    );
  }

  Widget _scale(String label, int value, ValueChanged<int> onChanged) {
    return MetricSlider(
      label: label,
      value: value.toDouble(),
      min: 0,
      max: 10,
      divisions: 10,
      onChanged: (next) => setState(() => onChanged(next.round())),
    );
  }

  Widget _mapScale(String label, Map<String, int> map, String key) {
    return _scale(label, map[key] ?? 0, (value) => map[key] = value);
  }

  Future<void> _save() async {
    setState(() => saving = true);
    final entry = widget.initial.copyWith(
      mood: mood,
      energy: energy,
      anxiety: anxiety,
      irritability: irritability,
      stress: stress,
      sleepHours: sleepHours,
      sleepQuality: sleepQuality,
      socialLoad: socialLoad,
      sensoryLoad: sensoryLoad,
      productivity: productivity,
      concentration: concentration,
      motivation: motivation,
      selfHarmThoughts: selfHarmThoughts,
      depression: depression,
      hypomania: hypomania,
      autismRelated: autismRelated,
      tags: _parseTags(tagsController.text),
      notes: notesController.text.trim(),
    );

    await ref.read(dailyRepositoryProvider).upsert(entry);
    ref.invalidate(todayEntryProvider);
    ref.invalidate(dailyEntriesProvider);
    ref.invalidate(periodReportProvider);

    if (!mounted) return;
    setState(() => saving = false);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Запись сохранена')));
  }

  List<String> _parseTags(String text) {
    return text
        .split(',')
        .map((tag) => tag.trim().toLowerCase())
        .where((tag) => tag.isNotEmpty)
        .toSet()
        .toList();
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.children,
    this.initiallyExpanded = true,
  });

  final String title;
  final List<Widget> children;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        shape: const RoundedRectangleBorder(side: BorderSide.none),
        title: Text(title, style: Theme.of(context).textTheme.titleMedium),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        children: children,
      ),
    );
  }
}
