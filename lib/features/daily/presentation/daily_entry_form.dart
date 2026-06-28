import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/safety_panel.dart';
import '../../../core/time/date_formats.dart';
import '../../../shared/widgets/metric_slider.dart';
import '../../parameters/data/tracking_parameter_repository.dart';
import '../../parameters/domain/tracking_parameter.dart';
import '../../reports/application/report_controller.dart';
import '../data/daily_repository.dart';
import '../domain/daily_entry.dart';

class DailyEntryForm extends ConsumerStatefulWidget {
  const DailyEntryForm({
    required this.initial,
    this.title,
    this.subtitle,
    this.showDateHeader = true,
    super.key,
  });

  final DailyEntry initial;
  final String? title;
  final String? subtitle;
  final bool showDateHeader;

  @override
  ConsumerState<DailyEntryForm> createState() => _DailyEntryFormState();
}

class _DailyEntryFormState extends ConsumerState<DailyEntryForm> {
  late Map<String, Object?> parameterValues;
  late TextEditingController notesController;
  late TextEditingController tagsController;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    _load(widget.initial);
  }

  @override
  void didUpdateWidget(covariant DailyEntryForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initial.id != widget.initial.id) {
      notesController.dispose();
      tagsController.dispose();
      _load(widget.initial);
    }
  }

  void _load(DailyEntry entry) {
    parameterValues = Map<String, Object?>.of(entry.parameterValues);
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
    final parameters = ref.watch(trackingParametersProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final title = widget.title ?? fullDayFormat.format(widget.initial.date);
    final subtitle = widget.subtitle ?? 'Отметь день в своём обычном списке.';

    return parameters.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Text('Не удалось открыть параметры: $error'),
      ),
      data: (allParameters) {
        final active =
            allParameters.where((parameter) => parameter.active).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            if (widget.showDateHeader) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  Icon(Icons.shield_outlined, color: colorScheme.primary),
                ],
              ),
              const SizedBox(height: 4),
              Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 18),
            ],
            for (var index = 0; index < active.length; index++) ...[
              _ParameterInput(
                parameter: active[index],
                value: _valueFor(active[index]),
                onChanged: (value) => setState(
                  () => parameterValues[active[index].id] = value,
                ),
              ),
              if (_needsSafetyAttention(active[index]))
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: SafetyPanel(),
                ),
              if (index != active.length - 1)
                Divider(color: colorScheme.outlineVariant),
            ],
            const SizedBox(height: 16),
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
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Заметка',
                hintText: 'Опционально',
                prefixIcon: Icon(Icons.notes_outlined),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: saving ? null : () => _save(active),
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
      },
    );
  }

  Object _valueFor(TrackingParameter parameter) {
    final stored = parameterValues[parameter.id];
    return switch (parameter.kind) {
      TrackingParameterKind.scale ||
      TrackingParameterKind.number =>
        stored is num
            ? stored.toDouble().clamp(parameter.min, parameter.max)
            : parameter.normalizedDefaultValue(),
      TrackingParameterKind.boolean =>
        stored is bool ? stored : parameter.normalizedDefaultValue(),
      TrackingParameterKind.choice => stored is String &&
              parameter.options.any((option) => option.id == stored)
          ? stored
          : parameter.normalizedDefaultValue(),
    };
  }

  bool _needsSafetyAttention(TrackingParameter parameter) {
    final value = _valueFor(parameter);
    return parameter.id == 'self_harm_thoughts' && value is num && value >= 2;
  }

  Future<void> _save(List<TrackingParameter> active) async {
    setState(() => saving = true);
    final values = Map<String, Object?>.of(parameterValues);
    for (final parameter in active) {
      values[parameter.id] = _valueFor(parameter);
    }
    final entry = widget.initial.copyWith(
      parameterValues: values,
      tags: _parseTags(tagsController.text),
      notes: notesController.text.trim(),
    );

    try {
      await ref.read(dailyRepositoryProvider).upsert(entry);
      ref.invalidate(todayEntryProvider);
      ref.invalidate(dailyEntryForDateProvider(widget.initial.date));
      ref.invalidate(dailyEntriesProvider);
      ref.invalidate(periodReportProvider);

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Запись сохранена')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось сохранить: $error')),
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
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

class _ParameterInput extends StatelessWidget {
  const _ParameterInput({
    required this.parameter,
    required this.value,
    required this.onChanged,
  });

  final TrackingParameter parameter;
  final Object value;
  final ValueChanged<Object> onChanged;

  @override
  Widget build(BuildContext context) {
    return switch (parameter.kind) {
      TrackingParameterKind.scale => _ScaleParameterInput(
          parameter: parameter,
          value: (value as num).toDouble(),
          onChanged: onChanged,
        ),
      TrackingParameterKind.number => _NumberParameterInput(
          parameter: parameter,
          value: (value as num).toDouble(),
          onChanged: onChanged,
        ),
      TrackingParameterKind.boolean => SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(parameter.name),
          subtitle: Text(value == true ? 'Да' : 'Нет'),
          value: value == true,
          onChanged: onChanged,
        ),
      TrackingParameterKind.choice => _ChoiceParameterInput(
          parameter: parameter,
          value: value as String,
          onChanged: onChanged,
        ),
    };
  }
}

class _ScaleParameterInput extends StatelessWidget {
  const _ScaleParameterInput({
    required this.parameter,
    required this.value,
    required this.onChanged,
  });

  final TrackingParameter parameter;
  final double value;
  final ValueChanged<Object> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        MetricSlider(
          label: parameter.name,
          value: value,
          min: parameter.min,
          max: parameter.max,
          divisions: parameter.divisions,
          onChanged: (next) => onChanged(_snap(next, parameter.step)),
          formatValue: parameter.formatValue,
        ),
        if (parameter.minLabel.isNotEmpty || parameter.maxLabel.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    parameter.minLabel,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
                Expanded(
                  child: Text(
                    parameter.maxLabel,
                    textAlign: TextAlign.right,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  double _snap(double value, double step) {
    return ((value - parameter.min) / step).round() * step + parameter.min;
  }
}

class _NumberParameterInput extends StatelessWidget {
  const _NumberParameterInput({
    required this.parameter,
    required this.value,
    required this.onChanged,
  });

  final TrackingParameter parameter;
  final double value;
  final ValueChanged<Object> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: Row(
        children: [
          Expanded(
            child: Text(
              parameter.name,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
          IconButton.outlined(
            tooltip: 'Уменьшить',
            onPressed: value <= parameter.min
                ? null
                : () => onChanged(
                      (value - parameter.step).clamp(
                        parameter.min,
                        parameter.max,
                      ),
                    ),
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
            width: 72,
            child: Text(
              parameter.formatValue(value),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton.outlined(
            tooltip: 'Увеличить',
            onPressed: value >= parameter.max
                ? null
                : () => onChanged(
                      (value + parameter.step).clamp(
                        parameter.min,
                        parameter.max,
                      ),
                    ),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}

class _ChoiceParameterInput extends StatelessWidget {
  const _ChoiceParameterInput({
    required this.parameter,
    required this.value,
    required this.onChanged,
  });

  final TrackingParameter parameter;
  final String value;
  final ValueChanged<Object> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = parameter.options.any((option) => option.id == value)
        ? value
        : parameter.options.first.id;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              parameter.name,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: DropdownButton<String>(
              value: selected,
              isExpanded: true,
              items: [
                for (final option in parameter.options)
                  DropdownMenuItem(
                    value: option.id,
                    child: Text(
                      option.label,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (next) {
                if (next != null) onChanged(next);
              },
            ),
          ),
        ],
      ),
    );
  }
}
