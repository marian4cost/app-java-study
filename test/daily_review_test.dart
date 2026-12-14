import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/daily_review.dart';

import 'course_fixture.dart';

void main() {
  testWidgets('retries a missed review item and claims its daily XP', (
    tester,
  ) async {
    final lesson = loadLesson('pilhas.json');
    final exercise = lesson.exercises.first;
    final course = CourseFixture([lesson]);
    await course.recordReviewAttempt(lesson, exercise, correct: false);
    final right = exercise.data['answer'] as String;
    await tester.pumpWidget(
      MaterialApp(home: DailyReviewScreen(store: course)),
    );

    expect(find.text('Revisão diária'), findsOneWidget);
    await tester.tap(find.byType(OutlinedButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verificar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tente novamente.'), findsOneWidget);
    final rightIndex = exercise
        .entries('options')
        .indexWhere((option) => option['id'] == right);
    await tester.tap(find.byType(OutlinedButton).at(rightIndex));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verificar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Correto!'), findsOneWidget);
    await tester.tap(find.text('Concluir revisão'));
    await tester.pumpAndSettle();

    expect(find.text('Revisão concluída!'), findsOneWidget);
    expect(find.textContaining('+15 XP'), findsOneWidget);
    expect(course.xp, 15);
    expect(course.dailyReviewClaimed, isTrue);
  });

  testWidgets('shows an encouraging empty state when no review is due', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: DailyReviewScreen(store: CourseFixture([]))),
    );

    expect(find.text('Tudo em dia'), findsOneWidget);
    expect(find.text('Verificar'), findsNothing);
  });
}
