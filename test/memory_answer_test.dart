import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/lesson_content.dart';

import 'course_fixture.dart';

void main() {
  test('retornos fatoriais esperam o filho e propagam o produto', () {
    final exercise = loadLesson('curriculum/5-4.json').exercises.last;
    final steps = (exercise.data['answer']['operations'] as List)
        .cast<String>();
    final premature = MemoryRun.replay(exercise.scene, [steps[0], steps.last]);
    expect(premature.values, [3]);
    expect(premature.error, contains('aguarda fatorial(2)'));
    final run = MemoryRun.replay(exercise.scene, steps);
    expect(run.values, isEmpty);
    expect(run.returns, [null, null, null, 1, 2, 6]);
    expect(run.status, 'fatorial(3) retorna 3 × 2 = 6.');
  });

  test('religar prox preserva os nós e permite desfazer um ciclo', () {
    const scene = <String, dynamic>{
      'structure': 'linked_list',
      'initialValues': [10, 20],
      'head': 'a',
      'nodes': [
        {'id': 'a', 'value': 10, 'next': 'b'},
        {'id': 'b', 'value': 20, 'next': 'null'},
        {'id': 'novo', 'value': 5, 'next': 'null'},
      ],
      'actions': [
        {'id': 'cycle', 'op': 'setNext', 'node': 'b', 'target': 'a'},
        {'id': 'fix', 'op': 'setNext', 'node': 'b', 'target': 'null'},
        {'id': 'bridge', 'op': 'setNext', 'node': 'novo', 'target': 'a'},
        {'id': 'insert', 'op': 'setHead', 'target': 'novo'},
        {'id': 'start', 'op': 'startCursor'},
        {'id': 'advance', 'op': 'advanceCursor'},
        {'id': 'remove', 'op': 'setHead', 'target': 'a'},
      ],
    };
    final cyclic = MemoryRun.replay(scene, ['cycle']);
    expect(cyclic.error, contains('não termina em null'));
    final run = MemoryRun.replay(scene, [
      'cycle',
      'fix',
      'bridge',
      'insert',
      'start',
      'advance',
      'remove',
    ]);
    expect(run.error, isNull);
    expect(run.listHead, 'a');
    expect(run.cursor, 'a');
    expect(run.linkedOrder.map((node) => node.id), ['a', 'b']);
    expect(run.nodes.map((node) => node.id), ['a', 'b', 'novo']);
    expect(run.returns, [null, null, null, null, 5, 10, null]);
  });

  test(
    'referências do catálogo reconstroem aliases e null após reabrir a tentativa',
    () {
      final exercise = loadLesson('curriculum/3-3.json').exercises.last;
      final answer = (exercise.data['answer'] as List).cast<String>();
      final steps = exercise.entries('steps');
      final stagedBindings = <Map<String, String>>[
        for (var i = 1; i <= answer.length; i++)
          ReferenceRun.replay(exercise, answer.take(i).toList()).bindings,
      ];
      expect(
        stagedBindings.any(
          (bindings) =>
              bindings.values.where((value) => value != 'null').length >
              bindings.values.where((value) => value != 'null').toSet().length,
        ),
        isTrue,
      );
      expect(
        stagedBindings.any((bindings) => bindings.containsValue('null')),
        isTrue,
      );
      for (final (i, _) in answer.indexed) {
        expect(stagedBindings[i][steps[i]['variable']], answer[i]);
      }
      expect(exercise.isCorrect(jsonDecode(jsonEncode(answer))), isTrue);
      expect(
        exercise.canVerify([...answer.take(answer.length - 1), 'inexistente']),
        isFalse,
      );
    },
  );

  test(
    'vetores respeitam limites e aceitam trocar um par em qualquer ordem',
    () {
      for (final phase in ['4-1', '4-3']) {
        final exercise = loadLesson('curriculum/$phase.json').exercises.last;
        final operations = (exercise.data['answer'] as List)
            .map((step) => (step as List).cast<int>())
            .toList();
        final run = ArrayRun.replay(exercise, operations);
        expect(run.valid, isTrue, reason: phase);
        expect(run.values, exercise.data['finalValues'], reason: phase);
        expect(exercise.isCorrect(jsonDecode(jsonEncode(operations))), isTrue);
        final reversed = operations
            .map((indices) => indices.reversed.toList())
            .toList();
        expect(exercise.isCorrect(reversed), isTrue);
        final invalid = [
          [-1],
          ...operations.skip(1),
        ];
        expect(exercise.canVerify(invalid), isFalse);
        expect(ArrayRun.replay(exercise, invalid).valid, isFalse);
      }
    },
  );
}
