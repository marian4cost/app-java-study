import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/learning_progress.dart';
import 'package:java_gamificado/lesson_content.dart';
import 'package:java_gamificado/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final lesson = LessonContent.parse(File('pilhas.json').readAsStringSync());

  testWidgets('pilhas: cinco formatos, retomada e reforço a partir do JSON', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({'onboarding.completed': true});
    final preferences = await SharedPreferences.getInstance();
    final progress = LearningProgress(preferences);
    await tester.pumpWidget(JavaApp(preferences: preferences, lesson: lesson));

    Future<void> tap(String label) async {
      final target = find.text(label);
      await tester.ensureVisible(target.first);
      await tester.tap(target.first);
      await tester.pumpAndSettle();
    }

    Future<void> verify() async {
      await tap('Verificar');
      expect(find.textContaining('Correto!'), findsOneWidget);
      await tap('Continuar');
    }

    await tap('Pilhas');
    await tap('Começar +25 XP');
    expect(find.text('O último sai primeiro'), findsOneWidget);
    await tap('Próximo');
    expect(find.text('Consultar o topo'), findsOneWidget);
    await tap('Praticar');

    await tap('3\n8');
    await tap('Verificar');
    expect(find.textContaining('Revise a resposta.'), findsOneWidget);
    expect(progress.coffees, 4);
    await tap('Continuar');

    await tap('pilha.push(2);');
    await tester.tap(find.byTooltip('Fechar lição'));
    await tester.pumpAndSettle();
    await tap('Pilhas');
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
    expect(find.text('20'), findsOneWidget);
    await verify();

    expect(find.text('Habilidades a reforçar'), findsOneWidget);
    await tap('8\n3');
    await verify();

    expect(find.text('Lição concluída!'), findsOneWidget);
    expect(progress.xp, 25);
    expect(progress.streak, 1);
    expect(await progress.complete(25), 0);
    await tap('Voltar à trilha');
    await tester.tap(find.byTooltip('Cartão de Bolso da fase'));
    await tester.pumpAndSettle();
    expect(find.text('Pilhas em 30 segundos'), findsOneWidget);
  });

  test('simulador valida a ordem e não remove em pilha vazia', () {
    final simulation = lesson.exercises.last;
    expect(simulation.isCorrect(['push20', 'push30', 'peek', 'pop']), isTrue);
    expect(simulation.isCorrect(['push20', 'push30', 'pop', 'peek']), isFalse);
    final empty = StackRun.replay(simulation.scene, ['pop', 'peek', 'pop']);
    expect(empty.values, isEmpty);
    expect(empty.returns, [10, null, null]);
    expect(empty.error, 'NoSuchElementException');
  });
}
