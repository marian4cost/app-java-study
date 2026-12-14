import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'course_fixture.dart';

void main() {
  testWidgets(
    'índice filtra cartões liberados e abre resumo com exemplo copiável',
    (tester) async {
      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      SharedPreferences.setMockInitialValues({'onboarding.completed': true});
      final preferences = await SharedPreferences.getInstance();
      final lesson = loadLesson('curriculum/1-1.json');
      final nextLesson = loadLesson('curriculum/1-2.json');
      final course = CourseFixture([lesson, nextLesson]);
      await course.complete(lesson);
      await tester.pumpWidget(JavaApp(preferences: preferences, store: course));

      await tester.tap(find.text('Cartões'));
      await tester.pumpAndSettle();

      expect(find.text(nextLesson.pocketCard['title']), findsOneWidget);
      await tester.tap(find.text('Desbloqueados'));
      await tester.pumpAndSettle();
      expect(find.text(lesson.pocketCard['title']), findsOneWidget);
      expect(find.text(nextLesson.pocketCard['title']), findsNothing);

      await tester.tap(find.text(lesson.pocketCard['title']));
      await tester.pumpAndSettle();
      expect(find.text('Exemplo Java'), findsOneWidget);
      expect(find.byType(SelectableText), findsWidgets);

      await tester.tap(find.byTooltip('Copiar programa Java'));
      await tester.pumpAndSettle();
      expect(copiedText, contains('class Main'));
      expect(copiedText, contains('System.out.println'));

      final testButton = find.text('Testar no Playground');
      await tester.ensureVisible(testButton);
      await tester.tap(testButton);
      await tester.pumpAndSettle();
      final editor = tester.widget<TextField>(
        find.byKey(const ValueKey('playground.editor')),
      );
      expect(editor.controller!.text, copiedText);
      expect(course.hasPlaygroundDraft, isFalse);
    },
  );

  testWidgets('filtro de desbloqueados informa quando não há resumos', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'onboarding.completed': true});
    final preferences = await SharedPreferences.getInstance();
    final course = CourseFixture([loadLesson('curriculum/1-1.json')]);
    await tester.pumpWidget(JavaApp(preferences: preferences, store: course));

    await tester.tap(find.text('Cartões'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Desbloqueados'));
    await tester.pumpAndSettle();

    expect(
      find.text('Nenhum Cartão de Bolso desbloqueado ainda.'),
      findsOneWidget,
    );
  });
  testWidgets('QA-11 abre o Cartão de Scanner com código e stdin', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'onboarding.completed': true});
    final preferences = await SharedPreferences.getInstance();
    final lesson = loadLesson('curriculum/1-3.json');
    final course = CourseFixture([lesson]);
    await course.complete(lesson);
    await course.setPlayground('class MeuRascunho {}');
    await tester.pumpWidget(JavaApp(preferences: preferences, store: course));

    await tester.tap(find.text('Cartões'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Operadores e entrada'));
    await tester.pumpAndSettle();

    final button = find.text('Testar no Playground');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();

    final editor = tester.widget<TextField>(
      find.byKey(const ValueKey('playground.editor')),
    );
    final input = tester.widget<TextField>(
      find.byKey(const ValueKey('playground.stdin')),
    );
    expect(editor.controller!.text, contains('Scanner'));
    expect(input.controller!.text, '18\n');
    expect(course.playground, 'class MeuRascunho {}');
  });
}
