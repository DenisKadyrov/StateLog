import 'package:flutter/material.dart';

import '../domain/tracking_parameter.dart';

class TrackingParameterList extends StatelessWidget {
  const TrackingParameterList({
    required this.parameters,
    required this.onReorder,
    required this.onEdit,
    required this.onToggle,
    super.key,
  });

  final List<TrackingParameter> parameters;
  final void Function(int oldIndex, int newIndex) onReorder;
  final ValueChanged<TrackingParameter> onEdit;
  final void Function(TrackingParameter parameter, bool active) onToggle;

  @override
  Widget build(BuildContext context) {
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: parameters.length,
      onReorderItem: onReorder,
      itemBuilder: (context, index) {
        final parameter = parameters[index];
        return DecoratedBox(
          key: ValueKey(parameter.id),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
          ),
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            onTap: () => onEdit(parameter),
            leading: ReorderableDragStartListener(
              index: index,
              child: const Tooltip(
                message: 'Изменить порядок',
                child: Icon(Icons.drag_handle),
              ),
            ),
            title: Text(parameter.name),
            subtitle: Text(_description(parameter)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: parameter.active,
                  onChanged: (active) => onToggle(parameter, active),
                ),
                IconButton(
                  tooltip: 'Редактировать',
                  onPressed: () => onEdit(parameter),
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _description(TrackingParameter parameter) {
    return switch (parameter.kind) {
      TrackingParameterKind.scale =>
        'Шкала ${_number(parameter.min)}…${_number(parameter.max)}, '
            'шаг ${_number(parameter.step)}',
      TrackingParameterKind.number =>
        'Число ${_number(parameter.min)}…${_number(parameter.max)}'
            '${parameter.unit.isEmpty ? '' : ' ${parameter.unit}'}',
      TrackingParameterKind.boolean => 'Да / нет',
      TrackingParameterKind.choice =>
        parameter.options.map((option) => option.label).join(' · '),
    };
  }

  String _number(double value) {
    return value == value.roundToDouble()
        ? value.round().toString()
        : value.toString();
  }
}
