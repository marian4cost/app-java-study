import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/main.dart';
import 'package:java_gamificado/lesson_content.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'course_fixture.dart';

void main() {
  testWidgets('QA-02 retoma a etapa e escolhas do onboarding após reabrir', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final course = CourseFixture([loadLesson('curriculum/1-1.json')]);

    await tester.pumpWidget(JavaApp(preferences: preferences, store: course));
    await tester.tap(find.text('Praticar projetos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('25 minutos/dia'));
    await tester.pumpAndSettle();

    expect(find.text('Quanto tempo por dia?'), findsOneWidget);
    expect(preferences.getInt('onboarding.step'), 1);
    expect(preferences.getInt('onboarding.goal'), 1);
    expect(preferences.getInt('onboarding.minutes'), 2);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(JavaApp(preferences: preferences, store: course));
    await tester.pumpAndSettle();

    expect(find.text('Quanto tempo por dia?'), findsOneWidget);
    expect(find.text('25 minutos/dia'), findsOneWidget);
    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();
    expect(find.text('Qual é seu objetivo?'), findsOneWidget);
    expect(find.text('Praticar projetos'), findsOneWidget);
  });

  for (final scale in [1.5, 2.0]) {
    testWidgets(
      'QA-16 onboarding cabe em viewport pequeno com fonte ${scale}x',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({});
        final preferences = await SharedPreferences.getInstance();
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: JavaApp(
              preferences: preferences,
              store: CourseFixture([loadLesson('curriculum/1-1.json')]),
            ),
          ),
        );

        expect(find.text('Qual é seu objetivo?'), findsOneWidget);
        final choice = find.text('Aprender do zero');
        if (tester.getRect(choice).bottom > 480) {
          await tester.drag(find.byType(ListView).first, const Offset(0, -180));
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(choice);
        await tester.tap(choice);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull, reason: 'textScaler $scale');
        expect(find.text('Continuar'), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Continuar'),
              )
              .onPressed,
          isNotNull,
        );
      },
    );
  }

  test('QA-09 reconhece NullPointerException e protege limites de vetor', () {
    final references = loadLesson('curriculum/3-3.json');
    final nullBug = references.exercises.singleWhere(
      (exercise) => exercise.data['exception'] == 'NullPointerException',
    );
    expect(nullBug.isCorrect(nullBug.data['answer']), isTrue);

    final arrays = loadLesson('curriculum/4-1.json');
    final arrayExercise = arrays.exercises.last;
    final outOfBounds = ArrayRun.replay(arrayExercise, [
      [arrayExercise.entries('steps').length],
    ]);
    expect(outOfBounds.valid, isFalse);
    expect(outOfBounds.values, arrayExercise.data['initial']);
    expect(
      arrayExercise.canVerify([
        [arrayExercise.data['initial'].length],
      ]),
      isFalse,
    );
  });

  testWidgets('QA-05 dois toques rápidos em Verificar descontam só uma vida', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'onboarding.completed': true});
    final preferences = await SharedPreferences.getInstance();
    final lesson = loadLesson('pilhas.json');
    final course = CourseFixture([lesson]);
    await tester.pumpWidget(JavaApp(preferences: preferences, store: course));
    final node = find.byKey(ValueKey('trail.phase.${lesson.id}'));
    await tester.ensureVisible(node);
    await tester.tap(node);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Começar lição'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Praticar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3\n8'));
    await tester.pumpAndSettle();

    final verify = find.text('Verificar');
    final position = tester.getCenter(verify);
    final firstTap = await tester.startGesture(position, pointer: 1);
    await firstTap.up();
    final secondTap = await tester.startGesture(position, pointer: 2);
    await secondTap.up();
    await tester.pumpAndSettle();

    expect(course.lives(lesson), 4);
    expect(find.bySemanticsLabel('Cafés restantes: 4 de 5'), findsOneWidget);
    expect(find.textContaining('Revise a resposta.'), findsOneWidget);
  });
}
