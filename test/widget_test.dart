import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'course_fixture.dart';

void main() {
  testWidgets('quatro passos, quatro abas e tokens no Playground', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final course = CourseFixture([
      loadLesson('curriculum/1-1.json'),
      loadLesson('curriculum/1-2.json'),
    ]);
    await tester.pumpWidget(JavaApp(preferences: preferences, store: course));

    Future<void> tap(String label) async {
      final target = find.text(label).first;
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    for (final choice in [
      'Aprender do zero',
      '15 minutos/dia',
      'Exemplo prático',
    ]) {
      await tap(choice);
      await tap('Continuar');
    }
    await tap('Começando agora');
    await tap('Começar');

    expect(find.text('Fundamentos de programação'), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(4));
    expect(find.text('Ranking'), findsNothing);
    await tap(course.lessons[1].title);
    expect(find.textContaining('Antes, conclua'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap('Playground');
    final field = find.byKey(const ValueKey('playground.editor'));
    await tester.enterText(field, 'int x');
    await tester.pumpAndSettle();
    await tap(';');
    expect(course.playground, 'int x;');
    await tap('Perfil');
    expect(find.text('15 minutos por dia'), findsOneWidget);
    expect(course.dailyGoal, 15);
    expect(preferences.getInt('onboarding.level'), 0);
    expect(preferences.getBool('onboarding.completed'), true);
  });
}
