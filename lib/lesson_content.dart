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

  static Future<LessonContent> load() async =>
      LessonContent.parse(await rootBundle.loadString('pilhas.json'));

  factory LessonContent.parse(String text) =>
      LessonContent._(jsonDecode(text) as Json);

  final Json data;
  final List<Exercise> exercises;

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
    return '$imports\n\nclass Main {\n'
        '  public static void main(String[] args) {\n'
        '${lines.join('\n')}\n'
        '  }\n}\n';
  }
}

enum ExerciseType {
  trace('trace', 'Previsão de saída'),
  parsons('parsons', 'Quebra-cabeça de código'),
  fillBlank('fill_blank', 'Preencher lacunas'),
  spotError('spot_error', 'Caça ao bug'),
  memory('memory_sim', 'Simulador de memória');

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
  };

  bool isCorrect(Object? response) {
    if (!canVerify(response)) return false;
    final answer = data['answer'];
    return switch (type) {
      ExerciseType.trace || ExerciseType.spotError => answer == response,
      ExerciseType.parsons => listEquals(answer as List, response as List),
      ExerciseType.fillBlank => mapEquals(answer as Map, response as Map),
      ExerciseType.memory => _checkStack(response as List),
    };
  }

  bool _checkStack(List operations) {
    final answer = data['answer'] as Json;
    if (!listEquals(answer['operations'] as List, operations)) return false;
    final run = StackRun.replay(scene, operations.cast<String>());
    return run.error == null &&
        listEquals(answer['finalValues'] as List, run.values) &&
        listEquals(answer['returns'] as List, run.returns);
  }
}

extension on List<ExerciseType> {
  ExerciseType byNameFromJson(String id) => firstWhere((type) => type.id == id);
}

class StackRun {
  StackRun.replay(Json scene, List<String> operations)
    : values = (scene['initialValues'] as List).cast<int>().toList() {
    final actions = {
      for (final action in (scene['actions'] as List).cast<Json>())
        action['id'] as String: action,
    };
    for (final id in operations) {
      final action = actions[id];
      switch (action?['op']) {
        case 'push':
          final value = action!['value'] as int;
          values.add(value);
          returns.add(null);
          status = '$value entrou no topo.';
        case 'peek':
          final value = values.lastOrNull;
          returns.add(value);
          status = 'peek() → ${value ?? 'null'}';
        case 'pop':
          if (values.isEmpty) {
            error = 'NoSuchElementException';
            status = 'Pilha vazia. pop() lançou $error.';
            returns.add(null);
          } else {
            final value = values.removeLast();
            returns.add(value);
            status = 'pop() → $value';
          }
        default:
          error = 'Operação inválida';
          status = error!;
      }
    }
  }

  final List<int> values;
  final List<int?> returns = [];
  String status = 'Toque em uma operação para começar.';
  String? error;
}
