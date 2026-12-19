import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/java_runner.dart';
import 'package:java_gamificado/trail.dart';
import 'package:java_gamificado/world_project.dart';
import 'package:java_gamificado/world_project_screen.dart';

import 'course_fixture.dart';

class _FakeRunner implements JavaRunner {
  final List<String> inputs = [];
  final Map<String, String> outputs;
  final JavaRunException? error;
  _FakeRunner(this.outputs, {this.error});

  @override
  Future<JavaRunResult> run(String source, {String stdin = ''}) async {
    inputs.add(stdin);
    if (error != null) throw error!;
    return JavaRunResult(status: 3, stdout: outputs[stdin] ?? '');
  }
}

void main() {
  test(
    'cada mundo tem enunciado, exemplo, starter e pelo menos três casos',
    () {
      expect(
        worldProjects.keys,
        containsAll(['fundamentos', 'controle', 'poo', 'estaticas', 'ed1']),
      );
      expect(worldProjects.length, 5);
      for (final project in worldProjects.values) {
        expect(project.objective, isNotEmpty);
        expect(project.example, contains('Entrada:'));
        expect(project.starterCode, contains('public class Main'));
        expect(project.hints, isNotEmpty);
        expect(project.cases.length, greaterThanOrEqualTo(3));
      }
    },
  );

  testWidgets(
    'valida casos em sequência e completa o mundo apenas ao passar todos',
    (tester) async {
      final project = worldProjects['controle']!;
      final runner = _FakeRunner({
        for (final c in project.cases) c.input: c.expected,
      });
      var completed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: WorldProjectScreen(
            project: project,
            completed: false,
            runner: runner,
            onSave: (_) async {},
            onComplete: () async => completed++,
          ),
        ),
      );
      final run = find.byKey(const ValueKey('worldProject.runAll'));
      await tester.scrollUntilVisible(
        run,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(run);
      await tester.pumpAndSettle();
      expect(runner.inputs, project.cases.map((c) => c.input).toList());
      expect(completed, 1);
      expect(
        find.text('Todos os casos passaram. Projeto concluído!'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'diagnostica execução offline sem apagar nem deixar de salvar o draft',
    (tester) async {
      final project = worldProjects['fundamentos']!;
      final runner = _FakeRunner(
        {},
        error: const JavaRunException('Sem conexão com o compilador.'),
      );
      String? saved;
      await tester.pumpWidget(
        MaterialApp(
          home: WorldProjectScreen(
            project: project,
            completed: false,
            runner: runner,
            onSave: (code) async => saved = code,
            onComplete: () async {},
          ),
        ),
      );
      const draft = 'public class Main { /* rascunho */ }';
      final editor = find.byKey(const ValueKey('worldProject.editor'));
      await tester.scrollUntilVisible(
        editor,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(editor, draft);
      await tester.pumpAndSettle();
      final run = find.byKey(const ValueKey('worldProject.runAll'));
      await tester.scrollUntilVisible(
        run,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(run);
      await tester.pumpAndSettle();
      expect(saved, draft);
      expect(
        find.textContaining('Sem conexão com o compilador.'),
        findsOneWidget,
      );
      expect(find.textContaining('Seu rascunho foi mantido.'), findsOneWidget);
      await tester.scrollUntilVisible(
        editor,
        -150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.widget<TextField>(editor).controller!.text, draft);
    },
  );

  testWidgets('abre o miniprojeto na trilha ao concluir as lições do Mundo', (
    tester,
  ) async {
    final lesson = loadLesson('curriculum/1-1.json');
    final store = CourseFixture([lesson]);
    await tester.pumpWidget(MaterialApp(home: Trail(store: store)));
    final node = find.byKey(const ValueKey('trail.project.fundamentos'));
    await tester.ensureVisible(node);
    expect(tester.widget<ListTile>(node).onTap, isNull);
    await store.complete(lesson);
    await tester.pumpWidget(
      MaterialApp(
        home: Trail(key: const ValueKey('updated'), store: store),
      ),
    );
    await tester.ensureVisible(node);
    await tester.tap(node);
    await tester.pumpAndSettle();
    expect(find.byType(WorldProjectScreen), findsOneWidget);
    expect(find.text('Calculadora de viagem'), findsOneWidget);
  });

  testWidgets(
    'alterar o código invalida casos aprovados e mostra a divergência da nova versão',
    (tester) async {
      tester.view.physicalSize = const Size(700, 1350);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final project = worldProjects['fundamentos']!;
      final runner = _FakeRunner({
        project.cases.first.input: project.cases.first.expected,
      });
      var completed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: WorldProjectScreen(
            project: project,
            completed: false,
            runner: runner,
            onSave: (_) async {},
            onComplete: () async => completed++,
          ),
        ),
      );
      final firstCase = find.text('EXECUTAR CASO').first;
      await tester.ensureVisible(firstCase);
      await tester.tap(firstCase);
      await tester.pumpAndSettle();
      expect(find.text('Passou'), findsOneWidget);

      final editor = find.byKey(const ValueKey('worldProject.editor'));
      await tester.ensureVisible(editor);
      await tester.enterText(editor, 'class Main {}');
      await tester.pumpAndSettle();
      expect(find.text('Passou'), findsNothing);

      final secondCase = find.text('EXECUTAR CASO').at(1);
      await tester.ensureVisible(secondCase);
      await tester.tap(secondCase);
      await tester.pumpAndSettle();
      expect(find.textContaining('Diferença na linha 1'), findsOneWidget);
      expect(completed, 0);
    },
  );
}
