import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/lesson_content.dart';

import 'course_fixture.dart';

void main() {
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
