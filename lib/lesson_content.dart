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
        if (RegExp(r'^curriculum/[1-5]-[1-9][0-9]*\.json$').hasMatch(path))
          path: path,
      'curriculum/5-1.json': 'pilhas.json',
    };
    final sorted = assets.keys.toList()
      ..sort((a, b) {
        final left = a.split('/').last.split(RegExp(r'[-.]'));
        final right = b.split('/').last.split(RegExp(r'[-.]'));
        final world = left.first.compareTo(right.first);
        return world == 0
            ? int.parse(left[1]).compareTo(int.parse(right[1]))
            : world;
      });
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
  variables('variable_sim', 'Simulador de variáveis'),
  references('reference_sim', 'Simulador de referências'),
  array('array_sim', 'Simulador de vetores');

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
  Json? get coaching => data['coaching'] as Json?;
  Json get feedback => data['feedback'] as Json;
  List<Json> entries(String key) => (data[key] as List).cast<Json>();
  List<String> get slots => (data['slots'] as List).cast<String>();

  String? diagnosis(Object? response) {
    switch (type) {
      case ExerciseType.trace:
        final choice = entries(
          'options',
        ).where((option) => option['id'] == response).firstOrNull;
        return choice == null
            ? null
            : 'Você previu “${choice['text']}”. Acompanhe a execução no exemplo.';
      case ExerciseType.spotError:
        final line = entries(
          'lines',
        ).indexWhere((line) => line['id'] == response);
        return line < 0
            ? null
            : 'Você marcou a linha ${line + 1}. Compare a preparação dos dados com a operação que falha.';
      case ExerciseType.fillBlank:
        if (response is! Map) return null;
        final expected = data['answer'] as Map;
        for (final (index, slot) in slots.indexed) {
          if (expected[slot] == response[slot]) continue;
          final token = entries(
            'tokens',
          ).where((item) => item['id'] == response[slot]).firstOrNull;
          if (token == null) return null;
          return 'Na lacuna ${index + 1}, o token escolhido foi “${token['text']}”. Veja que papel ele precisa cumprir.';
        }
        return null;
      case ExerciseType.variables:
      case ExerciseType.references:
        if (response is! List) return null;
        final expected = data['answer'] as List;
        for (var i = 0; i < response.length && i < expected.length; i++) {
          if (response[i] == expected[i]) continue;
          final variable = entries('steps')[i]['variable'];
          return 'Na etapa ${i + 1}, você marcou ${response[i]} para $variable. '
              'O valor correto era ${expected[i]}.';
        }
        return null;
      default:
        return null;
    }
  }

  bool canVerify(Object? response) => switch (type) {
    ExerciseType.trace || ExerciseType.spotError => response is String,
    ExerciseType.parsons =>
      response is List && response.length == entries('blocks').length,
    ExerciseType.fillBlank =>
      response is Map && slots.every(response.containsKey),
    ExerciseType.memory =>
      response is List &&
          response.isNotEmpty &&
          response.every((id) => id is String),
    ExerciseType.variables =>
      response is List &&
          response.length == entries('steps').length &&
          entries('steps').indexed.every(
            (entry) =>
                (entry.$2['choices'] as List).contains(response[entry.$1]),
          ),
    ExerciseType.references =>
      response is List &&
          response.length == entries('steps').length &&
          response.every(
            (target) =>
                target == 'null' ||
                entries('objects').any((object) => object['id'] == target),
          ),
    ExerciseType.array =>
      response is List &&
          response.length == entries('steps').length &&
          response.every(
            (indices) =>
                indices is List && indices.every((index) => index is int),
          ) &&
          ArrayRun.replay(this, _indexOperations(response)).valid,
  };

  bool isCorrect(Object? response) {
    if (!canVerify(response)) return false;
    final answer = data['answer'];
    return switch (type) {
      ExerciseType.trace || ExerciseType.spotError => answer == response,
      ExerciseType.parsons ||
      ExerciseType.variables ||
      ExerciseType.references => listEquals(answer as List, response as List),
      ExerciseType.fillBlank => mapEquals(answer as Map, response as Map),
      ExerciseType.memory => _checkMemory(response as List),
      ExerciseType.array => _checkArray(_indexOperations(response as List)),
    };
  }

  bool _checkMemory(List operations) {
    final answer = data['answer'] as Json;
    if (!listEquals(answer['operations'] as List, operations)) return false;
    final run = MemoryRun.replay(scene, operations.cast<String>());
    return run.error == null &&
        listEquals(answer['finalValues'] as List, run.values) &&
        listEquals(answer['returns'] as List, run.returns) &&
        (!answer.containsKey('finalHead') || answer['finalHead'] == run.head);
  }

  List<List<int>> _indexOperations(List response) =>
      response.map((indices) => (indices as List).cast<int>()).toList();

  bool _checkArray(List<List<int>> operations) {
    final expected = _indexOperations(data['answer'] as List);
    // Comparing or swapping the same two cells is valid in either tap order.
    final correctIndices = operations.indexed.every(
      (entry) => setEquals(entry.$2.toSet(), expected[entry.$1].toSet()),
    );
    return correctIndices &&
        listEquals(
          data['finalValues'] as List,
          ArrayRun.replay(this, operations).values,
        );
  }
}

extension on List<ExerciseType> {
  ExerciseType byNameFromJson(String id) => firstWhere((type) => type.id == id);
}

class ReferenceRun {
  ReferenceRun.replay(Exercise exercise, List<String> selections)
    : bindings = {
        for (final (i, step)
            in exercise.entries('steps').take(selections.length).indexed)
          step['variable'] as String: selections[i],
      };

  final Map<String, String> bindings;
}

class ArrayRun {
  ArrayRun.replay(Exercise exercise, List<List<int>> operations)
    : values = (exercise.data['initial'] as List).cast<int>().toList() {
    final steps = exercise.entries('steps');
    if (operations.length > steps.length) {
      _valid = false;
      return;
    }
    for (final (i, indices) in operations.indexed) {
      final action = steps[i]['action'];
      final count = action == 'inspect' ? 1 : 2;
      if (indices.length != count ||
          indices.toSet().length != count ||
          indices.any((index) => index < 0 || index >= values.length)) {
        _valid = false;
        return;
      }
      if (action == 'swap') {
        final first = indices[0];
        final second = indices[1];
        final temporary = values[first];
        values[first] = values[second];
        values[second] = temporary;
      }
    }
  }

  final List<int> values;
  bool _valid = true;
  bool get valid => _valid;
}

class MemoryNode {
  const MemoryNode(this.id, this.value, this.next);

  final String id;
  final int value;
  final String next;
}

class MemoryRun {
  MemoryRun.replay(Json scene, List<String> operations)
    : values = (scene['initialValues'] as List).cast<int>().toList(),
      capacity = scene['capacity'] as int?,
      head = scene['initialHead'] as int? ?? 0,
      listHead = scene['head'] as String? ?? 'null' {
    for (final node in (scene['nodes'] as List? ?? const []).cast<Json>()) {
      final id = node['id'] as String;
      _nodes[id] = MemoryNode(id, node['value'] as int, node['next'] as String);
    }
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
    final factorial =
        structure == 'call_stack' && scene['function'] == 'fatorial';
    for (final id in operations) {
      final action = actions[id];
      if (action != null && _nodes.isNotEmpty) {
        returns.add(_stepList(action));
        continue;
      }
      if (action != null && factorial) {
        returns.add(_stepFactorial(action));
        continue;
      }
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
    if (_nodes.isNotEmpty) {
      final chain = linkedOrder;
      values
        ..clear()
        ..addAll(chain.map((node) => node.value));
      if (chain.isNotEmpty && chain.last.next != 'null') {
        _fail('O percurso não termina em null. Confira as ligações prox.');
      }
    }
  }

  final List<int> values;
  final int? capacity;
  int head;
  String listHead;
  String cursor = 'null';
  final _nodes = <String, MemoryNode>{};
  final _childReturns = <int?>[];
  final List<int?> returns = [];
  String status = 'Toque em uma operação para começar.';
  String? error;

  List<MemoryNode> get nodes => _nodes.values.toList(growable: false);

  List<MemoryNode> get linkedOrder {
    final seen = <String>{};
    final chain = <MemoryNode>[];
    var id = listHead;
    while (seen.add(id)) {
      final node = _nodes[id];
      if (node == null) break;
      chain.add(node);
      id = node.next;
    }
    return chain;
  }

  int? get nextSlot {
    final size = capacity;
    return size == null ? null : (head + values.length) % size;
  }

  int? _fail(String message) {
    error ??= message;
    status = message;
    return null;
  }

  int? _stepList(Json action) {
    final target = action['target'] as String?;
    if (target != null && target != 'null' && !_nodes.containsKey(target)) {
      return _fail('Destino da referência inválido.');
    }
    switch (action['op']) {
      case 'setNext':
        final node = _nodes[action['node']];
        if (node == null || target == null) {
          return _fail('Escolha um nó e o destino de prox.');
        }
        _nodes[node.id] = MemoryNode(node.id, node.value, target);
        status = '${node.id}.prox → $target';
        return null;
      case 'setHead':
        if (target == null) return _fail('Escolha o destino de head.');
        listHead = target;
        status = 'Cabeça atualizada para $listHead.';
        return null;
      case 'startCursor':
        cursor = listHead;
      case 'advanceCursor':
        cursor = _nodes[cursor]?.next ?? 'null';
      default:
        return _fail('Operação inválida para lista encadeada.');
    }
    final value = _nodes[cursor]?.value;
    status = value == null
        ? 'Fim do percurso: atual é null.'
        : 'atual.dado em $cursor = $value.';
    return value;
  }

  int? _stepFactorial(Json action) {
    switch (action['op']) {
      case 'call':
        final n = action['value'] as int;
        if (n < 1 ||
            n > 12 ||
            (values.isNotEmpty &&
                (n != values.last - 1 || _childReturns.last != null))) {
          return _fail('A chamada recursiva deve reduzir n até chegar a 1.');
        }
        values.add(n);
        _childReturns.add(null);
        status = n == 1
            ? 'fatorial(1) chegou ao caso base.'
            : 'Entrou fatorial($n).';
        return null;
      case 'return':
        if (values.isEmpty) return _fail('A pilha de chamadas está vazia.');
        final n = values.last;
        final child = _childReturns.last;
        if (n > 1 && child == null) {
          return _fail('fatorial($n) ainda aguarda fatorial(${n - 1}).');
        }
        final result = n == 1 ? 1 : n * child!;
        values.removeLast();
        _childReturns.removeLast();
        if (_childReturns.isNotEmpty) {
          _childReturns[_childReturns.length - 1] = result;
        }
        status = n == 1
            ? 'fatorial(1) retorna 1.'
            : 'fatorial($n) retorna $n × $child = $result.';
        return result;
      default:
        return _fail('Operação inválida para a pilha de chamadas.');
    }
  }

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
