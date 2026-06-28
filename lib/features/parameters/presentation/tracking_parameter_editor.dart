import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../domain/tracking_parameter.dart';

Future<TrackingParameter?> showTrackingParameterEditor(
  BuildContext context, {
  TrackingParameter? initial,
  required int position,
}) {
  return showDialog<TrackingParameter>(
    context: context,
    builder: (context) => _TrackingParameterEditor(
      initial: initial,
      position: position,
    ),
  );
}

class _TrackingParameterEditor extends StatefulWidget {
  const _TrackingParameterEditor({
    required this.initial,
    required this.position,
  });

  final TrackingParameter? initial;
  final int position;

  @override
  State<_TrackingParameterEditor> createState() =>
      _TrackingParameterEditorState();
}

class _TrackingParameterEditorState extends State<_TrackingParameterEditor> {
  static const _uuid = Uuid();

  late final TextEditingController nameController;
  late final TextEditingController minController;
  late final TextEditingController maxController;
  late final TextEditingController stepController;
  late final TextEditingController defaultController;
  late final TextEditingController unitController;
  late final TextEditingController minLabelController;
  late final TextEditingController maxLabelController;
  late TrackingParameterKind kind;
  late bool booleanDefault;
  late List<_OptionDraft> options;
  String? errorText;

  @override
  void initState() {
    super.initState();
    final parameter = widget.initial;
    kind = parameter?.kind ?? TrackingParameterKind.scale;
    nameController = TextEditingController(text: parameter?.name ?? '');
    minController = TextEditingController(
      text: _numberText(parameter?.min ?? 0),
    );
    maxController = TextEditingController(
      text: _numberText(parameter?.max ?? 10),
    );
    stepController = TextEditingController(
      text: _numberText(parameter?.step ?? 1),
    );
    defaultController = TextEditingController(
      text: _numberText(
        parameter?.defaultValue is num
            ? (parameter!.defaultValue! as num).toDouble()
            : 0,
      ),
    );
    unitController = TextEditingController(text: parameter?.unit ?? '');
    minLabelController = TextEditingController(
      text: parameter?.minLabel ?? '',
    );
    maxLabelController = TextEditingController(
      text: parameter?.maxLabel ?? '',
    );
    booleanDefault = parameter?.defaultValue == true;
    options = parameter?.options
            .map(
              (option) => _OptionDraft(
                id: option.id,
                controller: TextEditingController(text: option.label),
              ),
            )
            .toList() ??
        [
          _newOption('Первый вариант'),
          _newOption('Второй вариант'),
        ];
  }

  @override
  void dispose() {
    nameController.dispose();
    minController.dispose();
    maxController.dispose();
    stepController.dispose();
    defaultController.dispose();
    unitController.dispose();
    minLabelController.dispose();
    maxLabelController.dispose();
    for (final option in options) {
      option.controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final numeric = kind == TrackingParameterKind.scale ||
        kind == TrackingParameterKind.number;

    return AlertDialog(
      title: Text(widget.initial == null ? 'Новый параметр' : 'Параметр'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                autofocus: widget.initial == null,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'Название',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<TrackingParameterKind>(
                initialValue: kind,
                decoration: const InputDecoration(labelText: 'Тип значения'),
                items: [
                  for (final value in TrackingParameterKind.values)
                    DropdownMenuItem(
                      value: value,
                      child: Text(value.label),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => kind = value);
                },
              ),
              if (numeric) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _NumberField(
                        controller: minController,
                        label: 'От',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _NumberField(
                        controller: maxController,
                        label: 'До',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _NumberField(
                        controller: stepController,
                        label: 'Шаг',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _NumberField(
                        controller: defaultController,
                        label: 'По умолчанию',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: unitController,
                        maxLength: 12,
                        decoration: const InputDecoration(
                          labelText: 'Единица',
                          hintText: 'ч, мин, мг',
                          counterText: '',
                        ),
                      ),
                    ),
                  ],
                ),
                if (kind == TrackingParameterKind.scale) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: minLabelController,
                          decoration: const InputDecoration(
                            labelText: 'Подпись минимума',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: maxLabelController,
                          decoration: const InputDecoration(
                            labelText: 'Подпись максимума',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
              if (kind == TrackingParameterKind.boolean) ...[
                const SizedBox(height: 8),
                SwitchListTile(
                  value: booleanDefault,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Значение по умолчанию'),
                  subtitle: Text(booleanDefault ? 'Да' : 'Нет'),
                  onChanged: (value) => setState(() => booleanDefault = value),
                ),
              ],
              if (kind == TrackingParameterKind.choice) ...[
                const SizedBox(height: 16),
                for (var index = 0; index < options.length; index++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: options[index].controller,
                            decoration: InputDecoration(
                              labelText: 'Вариант ${index + 1}',
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'Удалить вариант',
                          onPressed: options.length <= 2
                              ? null
                              : () => _removeOption(index),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                      ],
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: options.length >= 8 ? null : _addOption,
                    icon: const Icon(Icons.add),
                    label: const Text('Добавить вариант'),
                  ),
                ),
              ],
              if (errorText != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    errorText!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Сохранить'),
        ),
      ],
    );
  }

  void _addOption() {
    setState(() => options.add(_newOption('')));
  }

  void _removeOption(int index) {
    final removed = options.removeAt(index);
    removed.controller.dispose();
    setState(() {});
  }

  void _save() {
    try {
      final min = _parseNumber(minController.text, 'минимум');
      final max = _parseNumber(maxController.text, 'максимум');
      final step = _parseNumber(stepController.text, 'шаг');
      final choiceOptions = kind == TrackingParameterKind.choice
          ? [
              for (final option in options)
                TrackingOption(
                  id: option.id,
                  label: option.controller.text.trim(),
                ),
            ]
          : const <TrackingOption>[];
      final defaultValue = switch (kind) {
        TrackingParameterKind.scale ||
        TrackingParameterKind.number =>
          _parseNumber(defaultController.text, 'значение по умолчанию'),
        TrackingParameterKind.boolean => booleanDefault,
        TrackingParameterKind.choice => choiceOptions.any(
            (option) => option.id == widget.initial?.defaultValue,
          )
              ? widget.initial!.defaultValue!
              : choiceOptions.first.id,
      };
      final parameter = TrackingParameter(
        id: widget.initial?.id ?? 'parameter_${_uuid.v4()}',
        name: nameController.text.trim(),
        kind: kind,
        position: widget.initial?.position ?? widget.position,
        active: widget.initial?.active ?? true,
        version: widget.initial?.version ?? 1,
        min: min,
        max: max,
        step: step,
        defaultValue: defaultValue,
        unit: kind == TrackingParameterKind.scale ||
                kind == TrackingParameterKind.number
            ? unitController.text.trim()
            : '',
        minLabel: kind == TrackingParameterKind.scale
            ? minLabelController.text.trim()
            : '',
        maxLabel: kind == TrackingParameterKind.scale
            ? maxLabelController.text.trim()
            : '',
        options: choiceOptions,
      );
      parameter.validate();
      Navigator.of(context).pop(parameter);
    } on FormatException catch (error) {
      setState(() => errorText = error.message.toString());
    }
  }

  _OptionDraft _newOption(String label) {
    return _OptionDraft(
      id: 'option_${_uuid.v4()}',
      controller: TextEditingController(text: label),
    );
  }

  static double _parseNumber(String value, String label) {
    final parsed = double.tryParse(value.trim().replaceAll(',', '.'));
    if (parsed == null) {
      throw FormatException('Не удалось прочитать $label');
    }
    return parsed;
  }

  static String _numberText(double value) {
    return value == value.roundToDouble()
        ? value.round().toString()
        : value.toString();
  }
}

class _OptionDraft {
  const _OptionDraft({required this.id, required this.controller});

  final String id;
  final TextEditingController controller;
}

class _NumberField extends StatelessWidget {
  const _NumberField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
        signed: true,
      ),
      decoration: InputDecoration(labelText: label),
    );
  }
}
