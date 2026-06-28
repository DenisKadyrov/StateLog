import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/export/parameter_config_service.dart';
import '../data/tracking_parameter_repository.dart';
import '../domain/tracking_parameter.dart';
import 'tracking_parameter_editor.dart';
import 'tracking_parameter_list.dart';

class ParameterSetupGate extends ConsumerWidget {
  const ParameterSetupGate({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parameters = ref.watch(trackingParametersProvider);
    return parameters.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Не удалось открыть параметры: $error',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(trackingParametersProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Повторить'),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (parameters) =>
          parameters.isEmpty ? const _ParameterSetupScreen() : child,
    );
  }
}

class _ParameterSetupScreen extends ConsumerStatefulWidget {
  const _ParameterSetupScreen();

  @override
  ConsumerState<_ParameterSetupScreen> createState() =>
      _ParameterSetupScreenState();
}

class _ParameterSetupScreenState extends ConsumerState<_ParameterSetupScreen> {
  late List<TrackingParameter> parameters;
  bool saving = false;
  bool importing = false;

  @override
  void initState() {
    super.initState();
    parameters = TrackingParameter.starterSet();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
          children: [
            Text(
              'Что отмечать каждый день',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            Text(
              'Оставь нужное, измени порядок или добавь свои параметры.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            TrackingParameterList(
              parameters: parameters,
              onReorder: _reorder,
              onEdit: _edit,
              onToggle: _toggle,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => _edit(null),
              icon: const Icon(Icons.add),
              label: const Text('Добавить параметр'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: importing ? null : _import,
              icon: importing
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.file_open_outlined),
              label: const Text('Импортировать JSON'),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: saving ? null : _complete,
              icon: saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: const Text('Начать'),
            ),
          ],
        ),
      ),
    );
  }

  void _reorder(int oldIndex, int newIndex) {
    setState(() {
      final item = parameters.removeAt(oldIndex);
      parameters.insert(newIndex, item);
      parameters = _withPositions(parameters);
    });
  }

  Future<void> _edit(TrackingParameter? initial) async {
    final edited = await showTrackingParameterEditor(
      context,
      initial: initial,
      position: initial?.position ?? parameters.length,
    );
    if (edited == null) return;

    setState(() {
      if (initial == null) {
        parameters.add(edited);
      } else {
        final index = parameters.indexWhere((item) => item.id == initial.id);
        parameters[index] = edited;
      }
      parameters = _withPositions(parameters);
    });
  }

  void _toggle(TrackingParameter parameter, bool active) {
    if (!active &&
        parameters.where((item) => item.active).length == 1 &&
        parameter.active) {
      _message('Нужен хотя бы один активный параметр');
      return;
    }
    setState(() {
      final index = parameters.indexWhere((item) => item.id == parameter.id);
      parameters[index] = parameter.copyWith(active: active);
    });
  }

  Future<void> _import() async {
    setState(() => importing = true);
    try {
      final imported =
          await ref.read(parameterConfigServiceProvider).pickConfiguration();
      if (imported == null || !mounted) return;
      final confirmed = await _confirmImport(imported);
      if (confirmed && mounted) {
        setState(() => parameters = _withPositions(imported));
      }
    } on FormatException catch (error) {
      if (mounted) _message(error.message.toString());
    } catch (error) {
      if (mounted) _message('Не удалось прочитать JSON: $error');
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  Future<bool> _confirmImport(List<TrackingParameter> imported) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Использовать конфигурацию?'),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Параметров: ${imported.length}'),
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
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Отмена'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Использовать'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _complete() async {
    if (!parameters.any((parameter) => parameter.active)) {
      _message('Нужен хотя бы один активный параметр');
      return;
    }
    setState(() => saving = true);
    try {
      await ref
          .read(trackingParameterRepositoryProvider)
          .saveInitial(parameters);
      ref.invalidate(trackingParametersProvider);
    } catch (error) {
      if (mounted) {
        setState(() => saving = false);
        _message('Не удалось сохранить параметры: $error');
      }
    }
  }

  List<TrackingParameter> _withPositions(
    List<TrackingParameter> source,
  ) {
    return [
      for (var index = 0; index < source.length; index++)
        source[index].copyWith(position: index),
    ];
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }
}
