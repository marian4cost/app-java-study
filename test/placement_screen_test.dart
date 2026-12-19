import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/exercise_view.dart';
import 'package:java_gamificado/lesson_content.dart';
import 'package:java_gamificado/placement_screen.dart';

import 'course_fixture.dart';
import 'guided_review_fixture.dart';

void main() {
  final anatomy = loadLesson('curriculum/1-1.json');
  final target = loadLesson('curriculum/2-1.json');

  testWidgets('prova cobra oito questões e desconta vida por erro', (
    tester,
  ) async {
    final store = CourseFixture([anatomy, target]);
    await tester.pumpWidget(
      MaterialApp(
        home: PlacementScreen(
          store: store,
          targetWorldId: 'controle',
          targetWorldTitle: 'Controle de Fluxo',
        ),
      ),
    );

    expect(find.text('Controle de Fluxo'), findsOneWidget);
    expect(find.text('1/8'), findsOneWidget);
    expect(find.bySemanticsLabel('Cafés restantes: 5 de 5'), findsOneWidget);

    final exercise = anatomy.exercises.first;
    final options = exercise.entries('options');
    final wrongOption = options.firstWhere(
      (option) => option['id'] != exercise.data['answer'],
    );
    await tester.tap(
      find.widgetWithText(OutlinedButton, wrongOption['text'] as String),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('placement.verify')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(find.textContaining('Um café a menos.'), findsOneWidget);
    expect(find.bySemanticsLabel('Cafés restantes: 4 de 5'), findsOneWidget);
    expect(store.placedWorlds, isEmpty);
    expect(store.completedPhases, 0);
    expect(store.xp, 0);
  });

  testWidgets('prova concluída libera destino sem concluir nem dar XP', (
    tester,
  ) async {
    final store = CourseFixture([anatomy, target]);
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        home: const Scaffold(body: Text('Trilha')),
      ),
    );
    final resultFuture = navigatorKey.currentState!.push<bool>(
      MaterialPageRoute(
        builder: (_) => PlacementScreen(
          store: store,
          targetWorldId: 'controle',
          targetWorldTitle: 'Controle de Fluxo',
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (var question = 0; question < 8; question++) {
      final exercise = tester
          .widget<ExerciseView>(find.byType(ExerciseView))
          .exercise;
      await _answerCurrentExercise(tester, exercise);
      await tester.ensureVisible(
        find.byKey(const ValueKey('placement.verify')),
      );
      await tester.tap(find.byKey(const ValueKey('placement.verify')));
      await tester.pumpAndSettle();
      final nextLabel = question == 7 ? 'Concluir prova' : 'Próxima questão';
      expect(find.text(nextLabel), findsOneWidget);
      await tester.tap(find.text(nextLabel));
      await tester.pumpAndSettle();
    }

    expect(find.text('Nivelamento aprovado!'), findsOneWidget);
    expect(store.placedWorlds, ['controle']);
    expect(store.completedPhases, 0);
    expect(store.xp, 0);
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(await resultFuture, isTrue);
  });

  testWidgets('zerar vidas reprova, não aprova e permite recomeçar', (
    tester,
  ) async {
    final store = CourseFixture([anatomy, target]);
    await tester.pumpWidget(
      MaterialApp(
        home: PlacementScreen(
          store: store,
          targetWorldId: 'controle',
          targetWorldTitle: 'Controle de Fluxo',
        ),
      ),
    );

    final exercise = anatomy.exercises.first;
    final wrongOptions = exercise
        .entries('options')
        .where((option) => option['id'] != exercise.data['answer'])
        .toList();
    for (var attempt = 0; attempt < 5; attempt++) {
      final option = wrongOptions[attempt % wrongOptions.length];
      final choice = find.widgetWithText(
        OutlinedButton,
        option['text'] as String,
      );
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('placement.verify')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('Cafés restantes: ${4 - attempt} de 5'),
        findsOneWidget,
        reason: 'A resposta errada ${attempt + 1} deve descontar uma vida.',
      );
      if (attempt < 4) {
        await completeGuidance(tester, exercise);
        expect(find.text('1/8'), findsOneWidget);
        expect(find.text('Verificar'), findsOneWidget);
      }
    }

    expect(find.text('Seus cafés acabaram'), findsOneWidget);
    expect(find.bySemanticsLabel('Cafés restantes: 0 de 5'), findsOneWidget);
    expect(store.placedWorlds, isEmpty);
    expect(store.completedPhases, 0);
    expect(store.xp, 0);

    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(find.text('1/8'), findsOneWidget);
    expect(find.bySemanticsLabel('Cafés restantes: 5 de 5'), findsOneWidget);
  });

  testWidgets('sair da prova sem concluir não salva avanço', (tester) async {
    final store = CourseFixture([anatomy, target]);
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        home: const Scaffold(body: Text('Trilha')),
      ),
    );
    final resultFuture = navigatorKey.currentState!.push<bool>(
      MaterialPageRoute(
        builder: (_) => PlacementScreen(
          store: store,
          targetWorldId: 'controle',
          targetWorldTitle: 'Controle de Fluxo',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('placement.close')));
    await tester.pumpAndSettle();

    expect(await resultFuture, isNull);
    expect(store.placedWorlds, isEmpty);
    expect(store.completedPhases, 0);
    expect(store.xp, 0);
  });
}

Future<void> _answerCurrentExercise(
  WidgetTester tester,
  Exercise exercise,
) async {
  switch (exercise.type) {
    case ExerciseType.trace:
      final option = exercise
          .entries('options')
          .singleWhere((item) => item['id'] == exercise.data['answer']);
      await tester.tap(find.text(option['text'] as String));
    case ExerciseType.parsons:
      final blocks = {
        for (final block in exercise.entries('blocks'))
          block['id']: block['text'] as String,
      };
      for (final id in (exercise.data['answer'] as List).cast<String>()) {
        await tester.tap(find.widgetWithText(OutlinedButton, blocks[id]!));
        await tester.pumpAndSettle();
      }
    case ExerciseType.fillBlank:
      final answers = (exercise.data['answer'] as Map).cast<String, String>();
      final labels = {
        for (final token in exercise.entries('tokens'))
          token['id']: token['text'] as String,
      };
      for (final slot in exercise.slots) {
        await tester.tap(
          find.widgetWithText(ActionChip, labels[answers[slot]]!).last,
        );
        await tester.pumpAndSettle();
      }
    case ExerciseType.spotError:
      final answer = exercise.data['answer'];
      final lineIndex = exercise
          .entries('lines')
          .indexWhere((line) => line['id'] == answer);
      final line = exercise.entries('lines')[lineIndex];
      await tester.tap(find.text('${lineIndex + 1}  ${line['text']}'));
    case ExerciseType.memory:
      final operations = (exercise.data['answer'] as Map)['operations'] as List;
      final actions = {
        for (final action in exercise.entries('actions')) action['id']: action,
      };
      for (final id in operations.cast<String>()) {
        final action = actions[id]!;
        final op = action['op'] as String;
        final value = action['value'];
        final label = value == null ? '$op()' : '$op($value)';
        await tester.tap(find.widgetWithText(OutlinedButton, label));
        await tester.pumpAndSettle();
      }
    case ExerciseType.variables:
    case ExerciseType.references:
    case ExerciseType.array:
      fail(
        'The placement fixture should only use the five basic exercise types.',
      );
  }
  await tester.pumpAndSettle();
}
