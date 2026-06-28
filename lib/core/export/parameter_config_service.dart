import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart' as selector;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart' as sharing;

import '../../features/parameters/data/tracking_parameter_repository.dart';
import '../../features/parameters/domain/tracking_parameter.dart';

final parameterConfigServiceProvider = Provider<ParameterConfigService>((ref) {
  return ParameterConfigService(
    ref.watch(trackingParameterRepositoryProvider),
  );
});

class ParameterConfigService {
  ParameterConfigService(this._repository);

  final TrackingParameterRepository _repository;

  Future<void> shareConfiguration() async {
    final parameters = await _repository.list();
    final contents = encode(parameters);
    final directory = await getTemporaryDirectory();
    final file = File(
      '${directory.path}/statelog_parameters_'
      '${DateTime.now().millisecondsSinceEpoch}.json',
    );
    await file.writeAsString(contents, flush: true);
    await sharing.Share.shareXFiles(
      [sharing.XFile(file.path)],
      subject: 'StateLog parameter configuration',
    );
  }

  Future<List<TrackingParameter>?> pickConfiguration() async {
    const jsonFiles = selector.XTypeGroup(
      label: 'JSON',
      extensions: ['json'],
    );
    final file = await selector.openFile(acceptedTypeGroups: [jsonFiles]);
    if (file == null) return null;
    return decode(await file.readAsString());
  }

  static String encode(List<TrackingParameter> parameters) {
    final payload = {
      'schema_version': 1,
      'type': 'statelog_parameter_config',
      'exported_at': DateTime.now().toIso8601String(),
      'parameters':
          parameters.map((parameter) => parameter.toExportJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static List<TrackingParameter> decode(String contents) {
    final decoded = jsonDecode(contents);
    if (decoded is! Map) {
      throw const FormatException('Корень JSON должен быть объектом');
    }
    final payload = Map<String, Object?>.from(decoded);
    if (payload['schema_version'] != 1 ||
        payload['type'] != 'statelog_parameter_config') {
      throw const FormatException(
        'Это не конфигурация параметров StateLog версии 1',
      );
    }

    final rawParameters = payload['parameters'];
    if (rawParameters is! List || rawParameters.isEmpty) {
      throw const FormatException('В JSON нет параметров');
    }

    final parameters = <TrackingParameter>[];
    for (var index = 0; index < rawParameters.length; index++) {
      final raw = rawParameters[index];
      if (raw is! Map) {
        throw FormatException('Параметр ${index + 1} должен быть объектом');
      }
      parameters.add(
        TrackingParameter.fromExportJson(
          Map<String, Object?>.from(raw),
          fallbackPosition: index,
        ),
      );
    }
    parameters.sort((left, right) => left.position.compareTo(right.position));

    final ids = parameters.map((parameter) => parameter.id).toSet();
    if (ids.length != parameters.length) {
      throw const FormatException('В JSON повторяются ID параметров');
    }
    if (!parameters.any((parameter) => parameter.active)) {
      throw const FormatException('Нужен хотя бы один активный параметр');
    }
    return [
      for (var index = 0; index < parameters.length; index++)
        parameters[index].copyWith(position: index),
    ];
  }
}
