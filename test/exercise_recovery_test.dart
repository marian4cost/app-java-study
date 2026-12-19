import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/exercise_recovery.dart';
import 'package:java_gamificado/lesson_content.dart';

import 'course_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'o app carrega as fases novas dos cinco mundos e suas revisões',
    () async {
      final lessons = await LessonContent.loadAll();
      expect(lessons, hasLength(26));
      expect(lessons.last.phaseId, 'ordenacao-comparacao');
      expect(
        lessons
            .expand((lesson) => lesson.exercises)
            .where((exercise) => exercise.coaching?['transfer'] != null),
        hasLength(130),
      );
    },
  );

  testWidgets(
    'revisão mostra o primeiro estado errado e ensina de novo ao falhar na aplicação',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final lesson = loadLesson('curriculum/1-2.json');
      final exercise = lesson.exercises.last;
      final expected = (exercise.data['answer'] as List).cast<String>();
      final wrong = [...expected]
        ..[1] = (exercise.entries('steps')[1]['choices'] as List)
            .cast<String>()
            .firstWhere((choice) => choice != expected[1]);
      final transfer = exercise.coaching!['transfer'] as Json;
      final answer = transfer['answer'] as int;
      final options = (transfer['options'] as List).cast<String>();
      bool? reached;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: 1.5,
            maxScaleFactor: 1.5,
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  reached = await openExerciseRecovery(
                    context,
                    lesson: lesson,
                    exercise: exercise,
                    diagnosis: exercise.diagnosis(wrong),
                  );
                },
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );

      Future<void> tap(String label) async {
        final target = find.text(label);
        if (target.evaluate().isEmpty &&
            find.byType(ListView).evaluate().isNotEmpty) {
          await tester.scrollUntilVisible(
            target,
            140,
            scrollable: find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
        }
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap('Abrir');
      expect(find.textContaining('Na etapa 2'), findsOneWidget);
      await tap('Aplicar em outro exemplo');
      await tap(options[(answer + 1) % options.length]);
      await tap('Conferir resposta');
      expect(find.text('Rever o exemplo'), findsOneWidget);
      await tap('Rever o exemplo');
      expect(find.text('Exemplo resolvido · 1 de 2'), findsOneWidget);
      await tap('Tentar a aplicação novamente');
      await tap(options[answer]);
      await tap('Conferir resposta');
      await tap('Continuar');
      expect(reached, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
