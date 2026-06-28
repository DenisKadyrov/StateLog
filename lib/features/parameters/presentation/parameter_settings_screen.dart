import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/export/parameter_config_service.dart';
import '../../daily/data/daily_repository.dart';
import '../data/tracking_parameter_repository.dart';
import '../domain/tracking_parameter.dart';
import 'tracking_parameter_editor.dart';
import 'tracking_parameter_list.dart';

class ParameterSettingsScreen extends ConsumerStatefulWidget {
  const ParameterSettingsScreen({super.key});

  @override
  ConsumerState<ParameterSettingsScreen> createState() =>
      _ParameterSettingsScreenState();
}

class _ParameterSettingsScreenState
    extends ConsumerState<ParameterSettingsScreen> {
  bool importing = false;
  bool exporting = false;

  @override
  Widget build(BuildContext context) {
    final parameters = ref.watch(trackingParametersProvider);

    return parameters.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Text('Не удалось открыть параметры: $error'),
      ),
      data: (parameters) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Назад',
                onPressed: () => context.go('/settings'),
                icon: const Icon(Icons.arrow_back),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Параметры дня',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Один список в том порядке, в котором ты заполняешь день.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          TrackingParameterList(
            parameters: parameters,
            onReorder: (oldIndex, newIndex) =>
                _reorder(parameters, oldIndex, newIndex),
            onEdit: _edit,
            onToggle: (parameter, active) =>
                _toggle(parameters, parameter, active),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => _edit(null),
            icon: const Icon(Icons.add),
            label: const Text('Добавить параметр'),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: importing ? null : _import,
                  icon: importing
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.file_open_outlined),
                  label: const Text('Импорт'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: exporting ? null : _export,
                  icon: exporting
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.ios_share_outlined),
                  label: const Text('Экспорт'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _edit(TrackingParameter? initial) async {
    final current = ref.read(trackingParametersProvider).valueOrNull ?? [];
    final edited = await showTrackingParameterEditor(
      context,
      initial: initial,
      position: initial?.position ?? current.length,
    );
    if (edited == null) return;

    final repository = ref.read(trackingParameterRepositoryProvider);
    if (initial == null) {
      await repository.create(edited);
    } else {
      await repository.update(edited);
    }
    _refresh();
  }

  Future<void> _toggle(
    List<TrackingParameter> parameters,
    TrackingParameter parameter,
    bool active,
  ) async {
    if (!active &&
        parameter.active &&
        parameters.where((item) => item.active).length == 1) {
      _message('Нужен хотя бы один активный параметр');
      return;
    }
    await ref
        .read(trackingParameterRepositoryProvider)
        .setActive(parameter.id, active);
    _refresh();
  }

  Future<void> _reorder(
    List<TrackingParameter> parameters,
    int oldIndex,
    int newIndex,
  ) async {
    final reordered = [...parameters];
    final item = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, item);
    await ref
        .read(trackingParameterRepositoryProvider)
        .reorder(reordered.map((parameter) => parameter.id).toList());
    _refresh();
  }

  Future<void> _export() async {
    setState(() => exporting = true);
    try {
      await ref.read(parameterConfigServiceProvider).shareConfiguration();
    } catch (error) {
      if (mounted) _message('Не удалось экспортировать: $error');
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  Future<void> _import() async {
    setState(() => importing = true);
    try {
      final imported =
          await ref.read(parameterConfigServiceProvider).pickConfiguration();
      if (imported == null || !mounted) return;
      final mode = await _chooseImportMode(imported);
      if (mode == null) return;
      await ref
          .read(trackingParameterRepositoryProvider)
          .importConfiguration(imported, replace: mode == _ImportMode.replace);
      _refresh();
      if (mounted) _message('Конфигурация импортирована');
    } on FormatException catch (error) {
      if (mounted) _message(error.message.toString());
    } catch (error) {
      if (mounted) _message('Не удалось импортировать JSON: $error');
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  Future<_ImportMode?> _chooseImportMode(
    List<TrackingParameter> imported,
  ) {
    return showDialog<_ImportMode>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Импорт параметров'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Найдено: ${imported.length}'),
              const SizedBox(height: 10),
              Text(
                imported.map((parameter) => parameter.name).join(', '),
                maxLines: 6,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Отмена'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(_ImportMode.add),
            child: const Text('Добавить'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_ImportMode.replace),
            child: const Text('Заменить список'),
          ),
        ],
      ),
    );
  }

  void _refresh() {
    ref.invalidate(trackingParametersProvider);
    ref.invalidate(dailyEntriesProvider);
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }
}

enum _ImportMode { add, replace }
