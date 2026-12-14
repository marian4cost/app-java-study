import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/java_runner.dart';
import 'package:java_gamificado/playground.dart';

import 'course_fixture.dart';

class _Runner implements JavaRunner {
  String? source;
  String? input;
  JavaRunResult result = const JavaRunResult(
    status: 3,
    stdout: 'Olá, Java!',
    stderr: 'Aviso de teste',
    executionSeconds: 0.027,
  );
  JavaRunException? error;

  @override
  Future<JavaRunResult> run(String source, {String stdin = ''}) async {
    this.source = source;
    input = stdin;
    if (error case final failure?) throw failure;
    return result;
  }
}

void main() {
  testWidgets('executa o Main com stdin e mostra cada saída e o tempo', (
    tester,
  ) async {
    final runner = _Runner();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Playground(store: CourseFixture([]), runner: runner),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Entrada padrão'));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('playground.stdin')),
      '42',
    );
    await tester.tap(find.text('EXECUTAR'));
    await tester.pumpAndSettle();

    expect(runner.source, contains('public class Main'));
    expect(runner.input, '42');
    expect(find.text('stdout'), findsOneWidget);
    expect(find.text('Olá, Java!'), findsOneWidget);
    expect(find.text('stderr'), findsOneWidget);
    expect(find.text('27 ms'), findsOneWidget);

    runner.result = const JavaRunResult(
      status: 6,
      compilerOutput: 'Main.java:3',
    );
    await tester.tap(find.text('EXECUTAR'));
    await tester.pumpAndSettle();
    expect(find.text('Erro de compilação'), findsOneWidget);
    expect(find.text('Main.java:3'), findsOneWidget);
  });

  testWidgets(
    'mantém o editor disponível após falha e insere símbolo no cursor',
    (tester) async {
      final runner = _Runner()..error = const JavaRunException('Sem conexão.');
      final store = CourseFixture([]);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Playground(store: store, runner: runner),
          ),
        ),
      );
      final editor = find.byKey(const ValueKey('playground.editor'));
      await tester.enterText(editor, 'int n');
      await tester.tap(find.text('='));
      await tester.pump();
      await tester.tap(find.text('EXECUTAR'));
      await tester.pumpAndSettle();

      expect(store.playground, 'int n=');
      expect(find.text('Sem conexão.'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.ancestor(
                of: find.text('EXECUTAR'),
                matching: find.byType(FilledButton),
              ),
            )
            .onPressed,
        isNotNull,
      );
    },
  );
}
