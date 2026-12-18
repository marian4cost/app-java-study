import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/exercise_view.dart';
import 'package:java_gamificado/lesson_content.dart';
import 'package:java_gamificado/theme.dart';

void main() {
  testWidgets('circular queue labels logical ends and physical slots', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_queue));

    expect(find.text('INÍCIO'), findsOneWidget);
    expect(find.text('FIM'), findsOneWidget);
    expect(find.text('Slots físicos'), findsOneWidget);
    expect(
      find.text('Queue<Integer> fila = new ArrayDeque<>();'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'enqueue(33)'));
    await tester.pumpAndSettle();
    expect(find.text('fila.add(33);'), findsOneWidget);
    expect(find.text('[1] 33'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'dequeue()'));
    await tester.pumpAndSettle();

    expect(
      find.text('Integer removido = fila.remove();'),
      findsOneWidget,
    );
    expect(find.text('dequeue() → 11'), findsOneWidget);
    expect(find.text('[0] 22'), findsOneWidget);
    expect(find.text('[2] ·'), findsOneWidget);
  });

  testWidgets('linked list identifies nodes and shows explicit next ids', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_linkedList));

    expect(find.text('head → a'), findsOneWidget);
    expect(find.text('a → b'), findsOneWidget);
    expect(find.text('b → null'), findsOneWidget);
    expect(find.textContaining('[10 | b]'), findsOneWidget);
    expect(find.textContaining('[20 | null]'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'c.prox ← a'));
    await tester.pumpAndSettle();
    expect(find.text('c.prox = a;'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'head → c'));
    await tester.pumpAndSettle();
    expect(find.text('c → a'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'atual ← head'));
    await tester.pumpAndSettle();
    expect(find.text('atual → c'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'atual ← atual.prox'));
    await tester.pumpAndSettle();
    expect(find.text('atual → a'), findsOneWidget);
  });

  testWidgets('factorial stack shows calls, base case and real return', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_factorial));

    await tester.tap(find.widgetWithText(OutlinedButton, 'fatorial(3)'));
    await tester.pumpAndSettle();
    expect(find.text('int parcial = fatorial(3);'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'fatorial(2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'fatorial(1)'));
    await tester.pumpAndSettle();
    expect(find.text('fatorial(1)'), findsNWidgets(2));
    expect(find.text('caso base · chamada atual'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Retornar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Retorno real: 1'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Retornar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Retorno real: 2'), findsOneWidget);
    expect(
      find.textContaining('fatorial(2) retorna 2 × 1 = 2'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Retornar'));
    await tester.pumpAndSettle();
    expect(find.text('Retorno real: 6'), findsOneWidget);
    expect(find.text('Pilha vazia.'), findsOneWidget);
  });
}

Widget _app(Exercise exercise) => MaterialApp(
  theme: buildTheme(),
  home: Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: _Harness(exercise: exercise),
    ),
  ),
);

class _Harness extends StatefulWidget {
  const _Harness({required this.exercise});
  final Exercise exercise;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  Object? response;

  @override
  Widget build(BuildContext context) => ExerciseView(
    exercise: widget.exercise,
    response: response,
    enabled: true,
    onChanged: (value) => setState(() => response = value),
  );
}

Exercise _memory(String id, Map<String, dynamic> scene) => Exercise({
  'id': id,
  'type': 'memory_sim',
  'skillId': id,
  'prompt': 'Simule a estrutura.',
  'scene': scene,
  'code': '',
  'answer': {'operations': [], 'finalValues': [], 'returns': []},
  'feedback': {'correct': 'Certo.', 'retry': 'Tente de novo.'},
});

final _queue = _memory('queue-test', {
  'structure': 'queue',
  'capacity': 3,
  'initialHead': 2,
  'initialValues': [11, 22],
  'actions': [
    {'id': 'enqueue-33', 'op': 'enqueue', 'value': 33},
    {'id': 'dequeue', 'op': 'dequeue'},
  ],
});

final _linkedList = _memory('linked-test', {
  'structure': 'linked_list',
  'head': 'a',
  'initialValues': [10, 20],
  'nodes': [
    {'id': 'a', 'value': 10, 'next': 'b'},
    {'id': 'b', 'value': 20, 'next': 'null'},
    {'id': 'c', 'value': 99, 'next': 'null'},
  ],
  'actions': [
    {'id': 'head-c', 'op': 'setHead', 'target': 'c'},
    {'id': 'next-c', 'op': 'setNext', 'node': 'c', 'target': 'a'},
    {'id': 'start-cursor', 'op': 'startCursor'},
    {'id': 'advance-cursor', 'op': 'advanceCursor'},
  ],
});

final _factorial = _memory('factorial-test', {
  'structure': 'call_stack',
  'function': 'fatorial',
  'initialValues': [],
  'actions': [
    {'id': 'call-3', 'op': 'call', 'value': 3},
    {'id': 'call-2', 'op': 'call', 'value': 2},
    {'id': 'call-1', 'op': 'call', 'value': 1},
    {'id': 'return', 'op': 'return'},
  ],
});
