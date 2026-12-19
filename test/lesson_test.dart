import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/exercise_view.dart';
import 'package:java_gamificado/lesson_content.dart';
import 'package:java_gamificado/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'course_fixture.dart';
import 'guided_review_fixture.dart';

void main() {
  final lesson = loadLesson('pilhas.json');

  testWidgets('concluir 1.3 abre o Mundo 2 na trilha', (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding.completed': true});
    final preferences = await SharedPreferences.getInstance();
    final phases = [
      for (final phase in ['1-1', '1-2', '1-3', '2-1'])
        loadLesson('curriculum/$phase.json'),
    ];
    final course = CourseFixture(phases);
    await course.complete(phases[0]);
    await course.complete(phases[1]);
    final operators = phases[2];
    await course.saveDraft(
      operators,
      jsonEncode({
        'card': 2,
        'position': operators.exercises.length - 1,
        'practicing': true,
        'missed': <int>[],
        'response': operators.exercises.last.data['answer'],
        'correct': true,
        'lives': 5,
      }),
      lives: 5,
    );
    await tester.pumpWidget(JavaApp(preferences: preferences, store: course));

    await tester.tap(find.byKey(const ValueKey('trail.continue')));
    await tester.pumpAndSettle();
    expect(find.text('Continuar'), findsOneWidget);
    for (final label in ['Continuar', 'Voltar à trilha']) {
      final target = find.text(label);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    expect(course.isUnlocked(phases[3].id), isTrue);
    expect(find.text('Mundo 1 concluído!'), findsOneWidget);
    await tester.tap(find.text('Continuar na trilha'));
    await tester.pumpAndSettle();
    expect(find.text('Controle de fluxo'), findsOneWidget);
    expect(find.text('Novo Mundo · Mundo 2'), findsOneWidget);
    expect(
      find.byKey(ValueKey('trail.phase.${phases[3].id}')).hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('simulador restaura a previsão anterior ao desfazer', (
    tester,
  ) async {
    final exercise = loadLesson(
      'curriculum/1-2.json',
    ).exercises.singleWhere((item) => item.type == ExerciseType.variables);
    final expected = (exercise.data['answer'] as List).cast<String>();
    Object? response;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SingleChildScrollView(
              child: ExerciseView(
                exercise: exercise,
                response: response,
                enabled: true,
                onChanged: (value) => setState(() => response = value),
              ),
            ),
          ),
        ),
      ),
    );

    Future<void> choose(String value) async {
      final button = find.widgetWithText(OutlinedButton, value);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    expect(exercise.canVerify(response), isFalse);
    await choose(expected.first);
    expect(find.text('Etapa 2 de ${expected.length}'), findsOneWidget);
    await tester.tap(find.text('Desfazer etapa'));
    await tester.pumpAndSettle();
    expect(response, isEmpty);
    expect(find.text('Etapa 1 de ${expected.length}'), findsOneWidget);
    for (final value in expected) {
      await choose(value);
    }
    expect(exercise.canVerify(response), isTrue);
    expect(exercise.isCorrect(response), isTrue);
    expect(find.textContaining('Previsão pronta'), findsOneWidget);
  });

  test('fila circular reutiliza o primeiro índice e desloca a frente', () {
    const scene = <String, dynamic>{
      'structure': 'queue',
      'capacity': 3,
      'initialHead': 2,
      'initialValues': <int>[],
      'actions': [
        {'id': 'e1', 'op': 'enqueue', 'value': 11},
        {'id': 'e2', 'op': 'enqueue', 'value': 22},
        {'id': 'd', 'op': 'dequeue'},
      ],
    };
    final wrapped = MemoryRun.replay(scene, ['e1', 'e2']);
    expect(wrapped.head, 2);
    expect(wrapped.slots, [22, null, 11]);
    expect(wrapped.nextSlot, 1);
    final removed = MemoryRun.replay(scene, ['e1', 'e2', 'd']);
    expect(removed.head, 0);
    expect(removed.slots, [22, null, null]);
    final full = MemoryRun.replay(scene, ['e1', 'e2', 'e1', 'e2']);
    expect(full.error, 'Fila cheia');
    expect(full.values, [11, 22, 11]);
  });

  testWidgets('pilhas: cinco formatos, retomada e reforço a partir do JSON', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({'onboarding.completed': true});
    final preferences = await SharedPreferences.getInstance();
    final queue = loadLesson('curriculum/5-2.json');
    final progress = CourseFixture([lesson, queue]);
    await tester.pumpWidget(JavaApp(preferences: preferences, store: progress));

    Future<void> tap(String label) async {
      final phase = [
        lesson,
        queue,
      ].where((item) => item.title == label).firstOrNull;
      final target = phase == null
          ? find.text(label)
          : find.byKey(ValueKey('trail.phase.${phase.id}'));
      await tester.ensureVisible(target.first);
      await tester.pumpAndSettle();
      await tester.tap(target.first);
      await tester.pumpAndSettle();
    }

    Future<void> verify() async {
      await tap('Verificar');
      expect(find.text('Resposta correta'), findsOneWidget);
      await tap('Continuar');
    }

    await tap(queue.title);
    expect(find.textContaining('Antes, conclua'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap(lesson.title);
    await tap('Começar lição');
    expect(find.text('O último sai primeiro'), findsOneWidget);
    await tap('Próximo');
    expect(find.text('Consultar o topo'), findsOneWidget);
    await tap('Praticar');

    await tap('3\n8');
    await tap('Verificar');
    expect(find.text('Vamos revisar o conceito'), findsOneWidget);
    expect(progress.lives(lesson), 4);
    await completeGuidance(tester, lesson.exercises.first);
    expect(progress.lives(lesson), 4);

    await tap('pilha.push(2);');
    await tap('Aprender');
    expect(find.text('Consultar o topo'), findsOneWidget);
    await tap('Praticar');
    expect(find.text('Quebra-cabeça de código'), findsOneWidget);
    final draft = jsonDecode(progress.draft(lesson)!) as Json;
    expect(draft['response'], isNotEmpty);
    await tester.tap(find.byTooltip('Fechar lição'));
    await tester.pumpAndSettle();
    await tap(lesson.title);
    await tap('Retomar lição');
    expect(find.text('Quebra-cabeça de código'), findsOneWidget);
    await tap('pilha.push(7);');
    await tap('pilha.pop();');
    await tap('System.out.println(pilha.peek());');
    await verify();

    await tap('peek');
    await tap('pop');
    await verify();

    await tap('4  pilha.pop();');
    await verify();

    await tap('push(20)');
    await tap('push(30)');
    await tap('peek()');
    expect(find.text('peek() → 30'), findsOneWidget);
    await tap('pop()');
    expect(find.text('pop() → 30'), findsOneWidget);
    expect(find.text('Integer removido = pilha.pop();'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    await verify();

    expect(find.text('HABILIDADES A REFORÇAR'), findsNothing);
    expect(find.text('Lição concluída!'), findsOneWidget);
    expect(progress.xp, 25);
    expect(progress.streak, 1);
    expect(await progress.complete(lesson), 0);
    await tap('Voltar à trilha');
    await tap(queue.title);
    expect(find.text('Começar lição'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap('Cartões');
    final pocketTitle = lesson.pocketCard['title'] as String;
    await tap(pocketTitle);
    expect(find.text('Exemplo Java'), findsOneWidget);
  });

  testWidgets('esgota vidas, permite revisar e reinicia com cinco vidas', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'onboarding.completed': true});
    final preferences = await SharedPreferences.getInstance();
    final course = CourseFixture([lesson]);
    await course.saveDraft(
      lesson,
      jsonEncode({
        'card': 0,
        'position': 0,
        'practicing': true,
        'missed': <int>[],
        'charged': <int>[],
        'lives': 1,
      }),
      lives: 1,
    );
    await tester.pumpWidget(JavaApp(preferences: preferences, store: course));

    Future<void> tap(String label) async {
      final target = label == lesson.title
          ? find.byKey(ValueKey('trail.phase.${lesson.id}'))
          : find.text(label).first;
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(lesson.title);
    await tap('Retomar lição');
    await tap('3\n8');
    await tap('Verificar');
    expect(find.text('Revisar meu erro'), findsOneWidget);
    await completeGuidance(tester, lesson.exercises.first);
    expect(find.text('Seus cafés acabaram!'), findsOneWidget);
    expect(course.lives(lesson), 0);
    final draft = jsonDecode(course.draft(lesson)!) as Json;
    expect(draft['missed'], [0]);
    expect(course.xp, 0);

    await tap('Revisar teoria da fase');
    expect(find.text('O último sai primeiro'), findsOneWidget);
    expect(course.lives(lesson), 0);
    await tester.tap(find.byTooltip('Fechar lição'));
    await tester.pumpAndSettle();
    await tap(lesson.title);
    await tap('Retomar lição');
    expect(find.text('Seus cafés acabaram!'), findsOneWidget);
    await tap('Reiniciar lição');
    expect(course.lives(lesson), 5);
    expect(find.text('O último sai primeiro'), findsOneWidget);
  });

  test('simulador valida a ordem e não remove em pilha vazia', () {
    final simulation = lesson.exercises.last;
    expect(simulation.isCorrect(['push20', 'push30', 'peek', 'pop']), isTrue);
    expect(simulation.isCorrect(['push20', 'push30', 'pop', 'peek']), isFalse);
    final empty = MemoryRun.replay(simulation.scene, ['pop', 'peek', 'pop']);
    expect(empty.values, isEmpty);
    expect(empty.returns, [10, null, null]);
    expect(empty.error, 'NoSuchElementException');
  });

  test(
    'fila, lista e quadros de chamadas reproduzem os resultados do catálogo',
    () {
      for (final phase in ['5-2', '5-3', '5-4']) {
        final courseLesson = loadLesson('curriculum/$phase.json');
        final simulation = courseLesson.exercises.singleWhere(
          (exercise) => exercise.type == ExerciseType.memory,
        );
        final answer = simulation.data['answer'] as Json;
        final sequence = (answer['operations'] as List).cast<String>();
        final run = MemoryRun.replay(simulation.scene, sequence);
        expect(run.values, answer['finalValues'], reason: phase);
        expect(run.returns, answer['returns'], reason: phase);
        if (answer.containsKey('finalHead')) {
          expect(run.head, answer['finalHead'], reason: phase);
        }
        expect(simulation.isCorrect(sequence), isTrue, reason: phase);
        expect(
          simulation.isCorrect(sequence.reversed.toList()),
          isFalse,
          reason: phase,
        );
      }
    },
  );
}
