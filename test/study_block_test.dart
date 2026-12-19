import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/lesson_screen.dart';

import 'course_fixture.dart';

void main() {
  testWidgets(
    'alterna teoria e prática em três miniatividades e retoma entre blocos',
    (tester) async {
      final lesson = loadLesson('curriculum/1-1.json');
      final course = CourseFixture([lesson]);
      Future<void> mount() => tester.pumpWidget(
        MaterialApp(
          home: LessonScreen(content: lesson, store: course),
        ),
      );
      Future<void> tap(String label) async {
        final target = find.text(label);
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> verify() async {
        await tap('Verificar');
        await tap('Continuar');
      }

      await mount();
      expect(find.text('Atividade 1 de 3'), findsOneWidget);
      expect(find.text('Main'), findsOneWidget);
      await tap('Próxima etapa');
      await tap('Próxima etapa');
      await tap('Praticar este bloco');
      await tap('5');
      await verify();
      for (final code in [
        '// mostra uma mensagem',
        'System.out.println("Oi");',
        'System.out.println("Java");',
      ]) {
        await tap(code);
      }
      await verify();

      expect(find.text('Atividade 2 de 3'), findsOneWidget);
      expect(find.text('Class'), findsOneWidget);
      expect(course.xp, 0);
      final draft = jsonDecode(course.draft(lesson)!) as Map;
      expect(draft['guided'], true);
      expect(draft['position'], 2);
      expect(draft['practicing'], false);
      await tester.pumpWidget(const SizedBox());
      await mount();
      expect(find.text('Atividade 2 de 3'), findsOneWidget);
      await tap('Praticar este bloco');
      await tap('"Oi"');
      await verify();
      await tap('3  System.out.println(4 / divisor);');
      await verify();

      expect(find.text('Atividade 3 de 3'), findsOneWidget);
      expect(find.text('//'), findsOneWidget);
      await tap('Praticar este bloco');
      await tap('Primeira aula');
      await verify();
      expect(find.text('Lição concluída!'), findsOneWidget);
      expect(course.xp, lesson.xp);
      expect(course.draft(lesson), isNull);
    },
  );

  testWidgets('mantém a posição de um rascunho anterior às miniatividades', (
    tester,
  ) async {
    final lesson = loadLesson('curriculum/1-1.json');
    final course = CourseFixture([lesson]);
    await course.saveDraft(
      lesson,
      jsonEncode({'card': 2, 'position': 3, 'practicing': true, 'missed': []}),
      lives: 4,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: LessonScreen(content: lesson, store: course),
      ),
    );
    expect(find.text('Exercício 4 de 5'), findsOneWidget);
    expect(find.bySemanticsLabel('Cafés restantes: 4 de 5'), findsOneWidget);
    expect(find.text('Praticar este bloco'), findsNothing);
  });
}
