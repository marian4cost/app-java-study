import 'dart:async';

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
  Completer<JavaRunResult>? pending;
  int calls = 0;

  @override
  Future<JavaRunResult> run(String source, {String stdin = ''}) async {
    calls++;
    this.source = source;
    input = stdin;
    if (error case final failure?) throw failure;
    if (pending case final completer?) return completer.future;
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
      await tester.tap(find.byTooltip('Entrada padrão'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('playground.stdin')),
        '42',
      );
      await tester.tap(find.text('EXECUTAR'));
      await tester.pumpAndSettle();

      expect(store.playground, 'int n=');
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('playground.stdin')))
            .controller!
            .text,
        '42',
      );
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

  testWidgets('ignora toque duplo e mantém uma só execução ativa', (
    tester,
  ) async {
    final runner = _Runner()..pending = Completer<JavaRunResult>();
    final store = CourseFixture([]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Playground(store: store, runner: runner),
        ),
      ),
    );
    final runButton = find.text('EXECUTAR');
    await tester.tap(runButton);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.text('Executando…'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(runner.calls, 1);
    expect(find.byKey(const ValueKey('playground.editor')), findsOneWidget);
    expect(find.byKey(const ValueKey('playground.stdin')), findsNothing);
    runner.pending!.complete(const JavaRunResult(status: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('confirma a troca de código e recupera também stdin', (
    tester,
  ) async {
    final store = CourseFixture([]);
    var sample = PlaygroundSample('class Primeiro {}');
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: Column(
              children: [
                TextButton(
                  onPressed: () => setState(() {
                    sample = PlaygroundSample('class Exemplo {}', stdin: '21');
                  }),
                  child: const Text('Carregar exemplo'),
                ),
                Expanded(
                  child: Playground(store: store, sample: sample),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final editor = find.byKey(const ValueKey('playground.editor'));
    await tester.enterText(editor, 'class MeuRascunho {}');
    await tester.tap(find.byTooltip('Entrada padrão'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('playground.stdin')),
      'entrada própria',
    );
    await tester.tap(find.text('Carregar exemplo'));
    await tester.pumpAndSettle();

    expect(find.text('Substituir o código atual?'), findsOneWidget);
    await tester.tap(find.text('Continuar editando'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(editor).controller!.text,
      'class MeuRascunho {}',
    );

    await tester.tap(find.text('Carregar exemplo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usar exemplo'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(editor).controller!.text,
      'class Exemplo {}',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('playground.stdin')))
          .controller!
          .text,
      '21',
    );

    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Restaurar rascunho anterior'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(editor).controller!.text,
      'class MeuRascunho {}',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('playground.stdin')))
          .controller!
          .text,
      'entrada própria',
    );
  });

  testWidgets('layout pequeno com texto ampliado mantém editor e tokens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const key = Key('playground.scaled');
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: Playground(key: key, store: CourseFixture([])),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('playground.editor')), findsOneWidget);
    final token = find.byKey(const ValueKey('playground.token.}'));
    expect(token, findsOneWidget);
    expect(find.textContaining('Java 17'), findsOneWidget);

    tester.view.viewInsets = const FakeViewPadding(bottom: 240);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getRect(token).bottom, lessThanOrEqualTo(400));
    expect(token.hitTestable(), findsOneWidget);
    expect(find.text('Console'), findsNothing);
  });

  testWidgets('informa a versão de Java configurada no executor', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Playground(
            store: CourseFixture([]),
            runner: const Judge0JavaRunner(javaVersion: '21'),
          ),
        ),
      ),
    );
    expect(find.textContaining('Java 21'), findsOneWidget);
    expect(find.byTooltip('Inserir }'), findsOneWidget);
    expect(
      find.text(
        'O código e a entrada (stdin) são enviados ao servidor de compilação apenas para execução.',
      ),
      findsOneWidget,
    );
  });
}
