import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef Json = Map<String, dynamic>;

class LessonContent {
  LessonContent._(this.data)
    : exercises = (data['exercises'] as List)
          .cast<Json>()
          .map(Exercise.new)
          .toList(growable: false);

  static Future<List<LessonContent>> loadAll() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = {
      for (final path in manifest.listAssets())
        if (RegExp(r'^curriculum/[1-5]-[1-4]\.json$').hasMatch(path))
          path: path,
      'curriculum/5-1.json': 'pilhas.json',
    };
    final sorted = assets.keys.toList()..sort();
    return Future.wait(
      sorted.map(
        (key) async =>
            LessonContent.parse(await rootBundle.loadString(assets[key]!)),
      ),
    );
  }

  factory LessonContent.parse(String text) =>
      LessonContent._(jsonDecode(text) as Json);

  final Json data;
  final List<Exercise> exercises;

  String get id => data['id'] as String;
  String get worldId => data['worldId'] as String;
  String get phaseId => data['phaseId'] as String;
  int get position => data['position'] as int;
  int get revision => data['revision'] as int;
  String get title => data['title'] as String;
  String get objective => data['objective'] as String;
  int get xp => data['xp'] as int;
  int get minutes => ((data['estimatedSeconds'] as int) / 60).ceil();
  String get draftKey => 'lesson.${data['id']}.${data['revision']}';
  List<Json> get cards => (data['cards'] as List).cast<Json>();
  Json get pocketCard => data['pocketCard'] as Json;
  Json get source => data['source'] as Json;
  Json get setup => data['setup'] as Json;

  String program(String body) {
    final imports = (setup['imports'] as List).join('\n');
    final lines = '${setup['body']}\n$body'
        .split('\n')
        .map((line) => '    $line');
    final members = setup['members'] as String? ?? '';
    final declarations = members.isEmpty ? '' : '$members\n';
    return '$imports\n\nclass Main {\n'
        '$declarations  public static void main(String[] args) {\n'
        '${lines.join('\n')}\n'
        '  }\n}\n';
  }
}

enum ExerciseType {
  trace('trace', 'Previsão de saída'),
  parsons('parsons', 'Quebra-cabeça de código'),
  fillBlank('fill_blank', 'Preencher lacunas'),
  spotError('spot_error', 'Caça ao bug'),
  memory('memory_sim', 'Simulador de memória'),
  variables('variable_sim', 'Simulador de variáveis');

  const ExerciseType(this.id, this.label);
  final String id;
  final String label;
}

class Exercise {
  Exercise(this.data)
    : type = ExerciseType.values.byNameFromJson(data['type'] as String);

  final Json data;
  final ExerciseType type;

  String get prompt => data['prompt'] as String;
  String get code => data['code'] as String;
  Json get scene => data['scene'] as Json;
  Json get feedback => data['feedback'] as Json;
  List<Json> entries(String key) => (data[key] as List).cast<Json>();
  List<String> get slots => (data['slots'] as List).cast<String>();

  bool canVerify(Object? response) => switch (type) {
    ExerciseType.trace || ExerciseType.spotError => response is String,
    ExerciseType.parsons =>
      response is List && response.length == entries('blocks').length,
    ExerciseType.fillBlank =>
      response is Map && slots.every(response.containsKey),
    ExerciseType.memory => response is List && response.isNotEmpty,
    ExerciseType.variables =>
      response is List &&
          response.length == entries('steps').length &&
          entries('steps').indexed.every(
            (entry) =>
                (entry.$2['choices'] as List).contains(response[entry.$1]),
          ),
  };

  bool isCorrect(Object? response) {
    if (!canVerify(response)) return false;
    final answer = data['answer'];
    return switch (type) {
      ExerciseType.trace || ExerciseType.spotError => answer == response,
      ExerciseType.parsons ||
      ExerciseType.variables => listEquals(answer as List, response as List),
      ExerciseType.fillBlank => mapEquals(answer as Map, response as Map),
      ExerciseType.memory => _checkMemory(response as List),
    };
  }

  bool _checkMemory(List operations) {
    final answer = data['answer'] as Json;
    if (!listEquals(answer['operations'] as List, operations)) return false;
    final run = MemoryRun.replay(scene, operations.cast<String>());
    return run.error == null &&
        listEquals(answer['finalValues'] as List, run.values) &&
        listEquals(answer['returns'] as List, run.returns);
  }
}

extension on List<ExerciseType> {
  ExerciseType byNameFromJson(String id) => firstWhere((type) => type.id == id);
}

class MemoryRun {
  MemoryRun.replay(Json scene, List<String> operations)
    : values = (scene['initialValues'] as List).cast<int>().toList(),
      capacity = scene['capacity'] as int?,
      head = scene['initialHead'] as int? ?? 0 {
    final actions = {
      for (final action in (scene['actions'] as List).cast<Json>())
        action['id'] as String: action,
    };
    final structure = scene['structure'];
    final allowed = switch (structure) {
      'stack' => {'push', 'peek', 'pop'},
      'queue' => {'enqueue', 'peek', 'dequeue'},
      'linked_list' => {'inserirInicio', 'inserirFim', 'peek', 'removerInicio'},
      'call_stack' => {'call', 'return'},
      _ => <String>{},
    };
    final firstIsHead = structure == 'queue' || structure == 'linked_list';
    for (final id in operations) {
      final action = actions[id];
      final op = action?['op'] as String?;
      if (!allowed.contains(op)) {
        error = 'Operação inválida';
        status = error!;
        returns.add(null);
        continue;
      }
      switch (op) {
        case 'push' || 'enqueue' || 'inserirFim' || 'call':
          if (op == 'enqueue' && values.length == capacity) {
            error = 'Fila cheia';
            status = 'Fila cheia. Remova um item antes de enfileirar.';
            returns.add(null);
            continue;
          }
          final value = action!['value'] as int;
          values.add(value);
          returns.add(null);
          status = '$op($value) · $value adicionado.';
        case 'inserirInicio':
          final value = action!['value'] as int;
          values.insert(0, value);
          returns.add(null);
          status = '$value é o novo primeiro nó.';
        case 'peek':
          final value = firstIsHead ? values.firstOrNull : values.lastOrNull;
          returns.add(value);
          status = 'peek() → ${value ?? 'null'}';
        case 'pop' || 'return' || 'dequeue' || 'removerInicio':
          if (values.isEmpty && (op == 'pop' || op == 'return')) {
            error = 'NoSuchElementException';
            status = '$op() lançou $error. A pilha está vazia.';
            returns.add(null);
            continue;
          }
          final value = values.isEmpty
              ? null
              : firstIsHead
              ? values.removeAt(0)
              : values.removeLast();
          if (op == 'dequeue' && value != null && capacity != null) {
            head = (head + 1) % capacity!;
          }
          returns.add(value);
          status = op == 'return' && value != null
              ? 'Saiu o quadro n = $value.'
              : '$op() → ${value ?? 'null'}';
      }
    }
  }

  final List<int> values;
  final int? capacity;
  int head;
  final List<int?> returns = [];
  String status = 'Toque em uma operação para começar.';
  String? error;

  List<int?> get slots {
    final size = capacity;
    if (size == null) return const [];
    final cells = List<int?>.filled(size, null);
    for (final (offset, value) in values.indexed) {
      cells[(head + offset) % size] = value;
    }
    return cells;
  }
}
