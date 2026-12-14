import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/exercise_view.dart';
import 'package:java_gamificado/lesson_content.dart';
import 'package:java_gamificado/theme.dart';

void main() {
  testWidgets('references show aliases to one Heap object and null', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: SingleChildScrollView(child: _Harness(exercise: _references)),
        ),
      ),
    );

    for (final label in ['Caixa azul', 'Caixa azul', 'null']) {
      final choice = find.widgetWithText(OutlinedButton, label);
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pumpAndSettle();
      final confirm = find.widgetWithText(FilledButton, 'Confirmar referência');
      await tester.ensureVisible(confirm);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
    }

    expect(find.text('a → caixa-1'), findsOneWidget);
    expect(find.text('b → caixa-1'), findsOneWidget);
    expect(find.text('c → null'), findsOneWidget);
    expect(find.text('Caixa azul'), findsOneWidget);
    expect(find.text('Etapa 4'), findsNothing);
    expect(find.text('Stack · etapas concluídas'), findsOneWidget);
  });

  testWidgets('array compare, swap and inspect update visible state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: SingleChildScrollView(child: _Harness(exercise: _array)),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('array-cell-0')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('array-cell-1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Comparação · índice 0 tem 5'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('array-cell-1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('array-cell-0')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Troca aplicada aos índices'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Índice 0, valor 2')), findsOneWidget);
    expect(find.byKey(const ValueKey('array-cell-0')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('array-cell-0')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('array-cell-2')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Índice 2 contém 9 · alvo: 9'), findsOneWidget);
    expect(find.text('Vetor · etapas concluídas'), findsOneWidget);
  });
}

class _Harness extends StatefulWidget {
  const _Harness({required this.exercise});
  final Exercise exercise;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  Object? response;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: ExerciseView(
      exercise: widget.exercise,
      response: response,
      enabled: true,
      onChanged: (value) => setState(() => response = value),
    ),
  );
}

final _references = Exercise({
  'id': 'refs-test',
  'type': 'reference_sim',
  'skillId': 'refs',
  'prompt': 'Rastreie as referências.',
  'objects': [
    {'id': 'caixa-1', 'label': 'Caixa azul'},
  ],
  'steps': [
    {'variable': 'a', 'instruction': 'Atribua a caixa a a.'},
    {'variable': 'b', 'instruction': 'Crie um alias para a caixa.'},
    {'variable': 'c', 'instruction': 'Atribua null a c.'},
  ],
  'answer': ['caixa-1', 'caixa-1', 'null'],
  'code': 'No a = new No();',
});

final _array = Exercise({
  'id': 'array-test',
  'type': 'array_sim',
  'skillId': 'array',
  'prompt': 'Rastreie o vetor.',
  'initial': [5, 2, 9],
  'steps': [
    {
      'action': 'compare',
      'instruction': 'Compare os dois primeiros.',
      'range': [0, 1],
    },
    {
      'action': 'swap',
      'instruction': 'Troque os dois primeiros.',
      'range': [0, 1],
    },
    {
      'action': 'inspect',
      'instruction': 'Consulte o valor alvo.',
      'range': [2, 2],
      'target': 9,
    },
  ],
  'answer': [
    [0, 1],
    [1, 0],
    [2],
  ],
  'target': 9,
  'finalValues': [2, 5, 9],
  'code': 'int[] valores = {5, 2, 9};',
});
