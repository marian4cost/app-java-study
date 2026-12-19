import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import 'lesson_content.dart';
import 'theme.dart';

class CodePanel extends StatelessWidget {
  const CodePanel({super.key, required this.code});
  final String code;

  static final _java = RegExp(
    r'\b(?:new|if|return|int|class|static|void|import|null|true|false)\b|\b\d+\b',
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: codeBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.border),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SelectableText.rich(
          TextSpan(
            children: [
              for (final span
                  in code
                      .splitMapJoin(
                        _java,
                        onMatch: (match) => '\u0001${match[0]}\u0001',
                        onNonMatch: (text) => text,
                      )
                      .split('\u0001')
                      .indexed)
                TextSpan(
                  text: span.$2,
                  style: span.$1.isOdd
                      ? const TextStyle(
                          color: Color(0xFFD0BCFF),
                          fontWeight: FontWeight.w700,
                        )
                      : null,
                ),
            ],
          ),
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 13,
            height: 1.45,
            color: codeForeground,
          ),
        ),
      ),
    );
  }
}

class ExerciseView extends StatefulWidget {
  const ExerciseView({
    super.key,
    required this.exercise,
    required this.response,
    required this.enabled,
    required this.onChanged,
  });

  final Exercise exercise;
  final Object? response;
  final bool enabled;
  final ValueChanged<Object?> onChanged;

  @override
  State<ExerciseView> createState() => _ExerciseViewState();
}

class _ExerciseViewState extends State<ExerciseView> {
  String? _activeSlot;
  String? _referenceTarget;

  Exercise get exercise => widget.exercise;
  bool get enabled => widget.enabled;
  List<String> get sequence => (widget.response as List? ?? []).cast<String>();
  Map<String, String> get slotValues =>
      (widget.response as Map? ?? {}).cast<String, String>();

  @override
  Widget build(BuildContext context) {
    return switch (exercise.type) {
      ExerciseType.trace => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CodePanel(code: exercise.code),
          const SizedBox(height: 12),
          for (final (index, option) in exercise.entries('options').indexed)
            _Choice(
              marker: String.fromCharCode(65 + index),
              label: option['text'] as String,
              selected: widget.response == option['id'],
              onTap: enabled ? () => widget.onChanged(option['id']) : null,
            ),
        ],
      ),
      ExerciseType.parsons => _buildParsons(context),
      ExerciseType.fillBlank => _buildFill(context),
      ExerciseType.spotError => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, line) in exercise.entries('lines').indexed)
            _Choice(
              label: '${index + 1}  ${line['text']}',
              selected: widget.response == line['id'],
              onTap: enabled ? () => widget.onChanged(line['id']) : null,
            ),
        ],
      ),
      ExerciseType.memory => _buildMemory(context),
      ExerciseType.variables => _buildVariables(context),
      ExerciseType.references => _buildReferences(context),
      ExerciseType.array => _buildArray(context),
    };
  }

  Widget _buildVariables(BuildContext context) {
    final steps = exercise.entries('steps');
    final next = sequence.length;
    final current = next < steps.length ? steps[next] : null;
    final values = <String, String?>{
      for (final step in steps) step['variable'] as String: null,
      for (var i = 0; i < next; i++)
        steps[i]['variable'] as String: sequence[i],
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionLabel('Memória prevista'),
        Semantics(
          liveRegion: true,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final entry in values.entries)
                _memoryBlock(context, entry.value ?? '—', label: entry.key),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (current != null) ...[
          _SectionLabel('Etapa ${next + 1} de ${steps.length}'),
          Text(
            current['instruction'] as String,
            style: const TextStyle(fontSize: 15, height: 1.25),
          ),
          const SizedBox(height: 8),
          Text('Qual é o valor de ${current['variable']}?'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final value in (current['choices'] as List).cast<String>())
                OutlinedButton(
                  onPressed: enabled
                      ? () => widget.onChanged([...sequence, value])
                      : null,
                  child: Text(
                    value,
                    style: const TextStyle(fontFamily: 'monospace'),
                  ),
                ),
            ],
          ),
        ] else
          const Text('Previsão pronta. Toque em Verificar para conferir.'),
        if (next > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.undo),
              label: const Text('Desfazer etapa'),
              onPressed: enabled
                  ? () => widget.onChanged(sequence.sublist(0, next - 1))
                  : null,
            ),
          ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Ver código Java'),
          children: [CodePanel(code: exercise.code)],
        ),
      ],
    );
  }

  List<String> get _referenceSelections =>
      (widget.response as List? ?? []).cast<String>().toList();

  Map<String, String> get _referenceBindings =>
      ReferenceRun.replay(exercise, _referenceSelections).bindings;

  Widget _buildReferences(BuildContext context) {
    final objects = exercise.entries('objects');
    final steps = exercise.entries('steps');
    final selections = _referenceSelections;
    final bindings = _referenceBindings;
    final next = selections.length;
    final current = next < steps.length ? steps[next] : null;
    final variables = steps
        .map((step) => step['variable'] as String)
        .toSet()
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          next < steps.length
              ? 'Stack · etapa ${next + 1} de ${steps.length}'
              : 'Stack · etapas concluídas',
          style: TextStyle(color: context.mint, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final stack = _referenceStack(context, variables, bindings);
            final heap = _referenceHeap(context, objects, bindings);
            final arrows = _referenceArrows(context, variables, bindings);
            if (MediaQuery.sizeOf(context).width < 520 ||
                constraints.maxWidth < 440) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  stack,
                  const SizedBox(height: 7),
                  arrows,
                  const SizedBox(height: 8),
                  heap,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: stack),
                const SizedBox(width: 8),
                SizedBox(width: 86, child: arrows),
                const SizedBox(width: 8),
                Expanded(child: heap),
              ],
            );
          },
        ),
        if (current != null) ...[
          const SizedBox(height: 14),
          _SectionLabel(current['instruction'] as String),
          Text('Para onde aponta ${current['variable']}?'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 7,
            runSpacing: 6,
            children: [
              for (final object in objects)
                _MemoryChoice(
                  label: object['label'] as String,
                  selected: _referenceTarget == object['id'],
                  onTap: enabled
                      ? () => setState(
                          () => _referenceTarget = object['id'] as String,
                        )
                      : null,
                ),
              _MemoryChoice(
                label: 'null',
                selected: _referenceTarget == 'null',
                onTap: enabled
                    ? () => setState(() => _referenceTarget = 'null')
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: enabled && _referenceTarget != null
                ? () {
                    widget.onChanged([...selections, _referenceTarget!]);
                    setState(() => _referenceTarget = null);
                  }
                : null,
            child: const Text('Confirmar referência'),
          ),
        ] else ...[
          if (selections.isNotEmpty)
            Text(
              'Última atribuição: ${steps.last['variable']} → ${selections.last}',
              style: TextStyle(color: context.mint),
            ),
          const Text('Rastreamento pronto. Toque em Verificar para conferir.'),
        ],
        if (next > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.undo),
              label: const Text('Desfazer etapa'),
              onPressed: enabled
                  ? () => widget.onChanged(selections.sublist(0, next - 1))
                  : null,
            ),
          ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Ver código Java'),
          children: [CodePanel(code: exercise.code)],
        ),
      ],
    );
  }

  Widget _referenceStack(
    BuildContext context,
    List<String> variables,
    Map<String, String> bindings,
  ) {
    final live = variables
        .where((variable) => bindings[variable] != 'null')
        .toList(growable: false);
    final nulls = variables
        .where((variable) => bindings[variable] == 'null')
        .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionLabel('Stack · variáveis'),
        for (final variable in live)
          _memoryBlock(context, bindings[variable] ?? '—', label: variable),
        for (final variable in nulls)
          _memoryBlock(context, 'null', label: variable),
        if (live.isEmpty && nulls.isEmpty)
          Text(
            'As variáveis aparecem conforme você as atribui.',
            style: TextStyle(color: context.muted),
          ),
      ],
    );
  }

  Widget _referenceArrows(
    BuildContext context,
    List<String> variables,
    Map<String, String> bindings,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionLabel('Referências'),
        for (final variable in variables)
          if (bindings[variable] case final String target)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Semantics(
                label: '$variable aponta para $target',
                child: Text(
                  '$variable → $target',
                  style: TextStyle(
                    color: context.mint,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            )
          else
            const SizedBox(height: 31),
      ],
    );
  }

  Widget _referenceHeap(
    BuildContext context,
    List<Json> objects,
    Map<String, String> bindings,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (objects.isEmpty)
          Text('O Heap está vazio.', style: TextStyle(color: context.muted))
        else
          for (final object in objects)
            _memoryBlock(
              context,
              object['label'] as String,
              label: object['id'] as String,
              description: _referencesTo(bindings, object['id'] as String),
            ),
        if (bindings.values.any((target) => target == 'null'))
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: _memoryBlock(context, 'null', label: 'sem objeto'),
          ),
      ],
    );
  }

  String _referencesTo(Map<String, String> bindings, String id) {
    final owners = bindings.entries
        .where((entry) => entry.value == id)
        .map((entry) => entry.key)
        .toList();
    return owners.isEmpty ? 'sem referências' : 'apontam ${owners.join(', ')}';
  }

  List<List<int>> get _arrayOperations {
    final value = widget.response;
    if (value is! List) return <List<int>>[];
    return value.map((operation) {
      if (operation is List<int>) return operation.toList();
      if (operation is List) return operation.cast<int>().toList();
      return <int>[];
    }).toList();
  }

  Widget _buildArray(BuildContext context) {
    final steps = exercise.entries('steps');
    final operations = _arrayOperations;
    final partial =
        operations.isNotEmpty &&
        !_arrayOperationComplete(steps, operations.length - 1, operations.last);
    final completedCount = operations.length - (partial ? 1 : 0);
    final currentIndex = completedCount;
    final current = currentIndex < steps.length ? steps[currentIndex] : null;
    final selected = partial ? operations.last : const <int>[];
    final lastCompletedSelection = completedCount == 0
        ? const <int>[]
        : operations[completedCount - 1];
    final run = ArrayRun.replay(
      exercise,
      operations.take(completedCount).toList(growable: false),
    );
    final range = current?['range'] is List
        ? (current!['range'] as List).cast<int>()
        : const <int>[];
    final action = current?['action'] as String?;
    final required = action == 'inspect' ? 1 : 2;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          current == null
              ? 'Vetor · etapas concluídas'
              : 'Etapa ${currentIndex + 1} de ${steps.length}',
          style: TextStyle(color: context.mint, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Semantics(
          label: 'Vetor atualizado por índice',
          liveRegion: true,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var index = 0; index < run.values.length; index++)
                  Padding(
                    padding: const EdgeInsets.only(right: 5),
                    child: _ArrayCell(
                      key: ValueKey('array-cell-$index'),
                      index: index,
                      value: run.values[index],
                      range:
                          range.length == 2 &&
                          index >= range[0] &&
                          index <= range[1],
                      selected: selected.contains(index),
                      emphasized: lastCompletedSelection.contains(index),
                      onTap:
                          current != null &&
                              enabled &&
                              selected.length < required &&
                              !selected.contains(index)
                          ? () => _selectArrayIndex(
                              operations,
                              completedCount,
                              selected,
                              index,
                            )
                          : null,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 11),
        if (current != null) ...[
          Text(
            current['instruction'] as String,
            style: const TextStyle(fontSize: 15, height: 1.25),
          ),
          const SizedBox(height: 6),
          Text(
            action == 'inspect'
                ? 'Toque no índice que deseja consultar.'
                : action == 'compare'
                ? 'Toque em dois índices para compará-los.'
                : 'Toque nos dois índices que deseja trocar.',
            style: TextStyle(color: context.muted),
          ),
        ] else ...[
          const Text('Rastreamento pronto. Toque em Verificar para conferir.'),
        ],
        if (lastCompletedSelection.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _arrayFeedback(
                steps[completedCount - 1],
                lastCompletedSelection,
                run.values,
              ),
              style: TextStyle(color: context.mint),
            ),
          ),
        if (completedCount > 0 || selected.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.undo),
              label: Text(
                selected.isNotEmpty ? 'Desfazer seleção' : 'Desfazer etapa',
              ),
              onPressed: enabled
                  ? () => widget.onChanged(
                      selected.isNotEmpty
                          ? [
                              ...operations.take(completedCount),
                              if (selected.length > 1)
                                selected.sublist(0, selected.length - 1),
                            ]
                          : operations.sublist(0, completedCount - 1),
                    )
                  : null,
            ),
          ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Ver código Java'),
          children: [CodePanel(code: exercise.code)],
        ),
      ],
    );
  }

  bool _arrayOperationComplete(
    List<Json> steps,
    int index,
    List<int> selected,
  ) {
    if (index >= steps.length) return true;
    final required = steps[index]['action'] == 'inspect' ? 1 : 2;
    return selected.length == required;
  }

  String _arrayFeedback(Json step, List<int> selected, List<int> values) {
    final action = step['action'] as String;
    if (action == 'inspect') {
      final index = selected.single;
      final target = exercise.data['target'];
      return 'Índice $index contém ${values[index]}'
          '${target == null ? '.' : ' · alvo: $target.'}';
    }
    final first = selected[0];
    final second = selected[1];
    if (action == 'compare') {
      return 'Comparação · índice $first tem ${values[first]}, índice '
          '$second tem ${values[second]}.';
    }
    return 'Troca aplicada aos índices $first e $second.';
  }

  void _selectArrayIndex(
    List<List<int>> operations,
    int completedCount,
    List<int> selected,
    int index,
  ) {
    widget.onChanged([
      ...operations.take(completedCount),
      [...selected, index],
    ]);
  }

  Widget _buildParsons(BuildContext context) {
    final blocks = exercise.entries('blocks');
    final labels = {
      for (final block in blocks)
        block['id'] as String: block['text'] as String,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionLabel('Sua sequência'),
        for (var i = 0; i < blocks.length; i++)
          if (i < sequence.length)
            _Choice(
              label: labels[sequence[i]]!,
              selected: true,
              onTap: enabled
                  ? () => widget.onChanged([...sequence]..removeAt(i))
                  : null,
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: context.border)),
                ),
                child: SizedBox(
                  height: 28,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(color: context.muted, fontSize: 12),
                    ),
                  ),
                ),
              ),
            ),
        const SizedBox(height: 10),
        const _SectionLabel('Linhas disponíveis'),
        for (final block in blocks)
          if (!sequence.contains(block['id']))
            _Choice(
              label: block['text'] as String,
              selected: false,
              onTap: enabled
                  ? () => widget.onChanged([...sequence, block['id'] as String])
                  : null,
            ),
      ],
    );
  }

  Widget _buildFill(BuildContext context) {
    final slots = exercise.slots;
    final tokens = exercise.entries('tokens');
    final labels = {
      for (final token in tokens)
        token['id'] as String: token['text'] as String,
    };
    final active =
        _activeSlot ??
        slots.where((slot) => !slotValues.containsKey(slot)).firstOrNull;
    final pattern = RegExp(r'\{\{([a-z0-9_-]+)\}\}');
    final spans = <InlineSpan>[];
    var offset = 0;
    for (final match in pattern.allMatches(exercise.code)) {
      final slot = match[1]!;
      final label = labels[slotValues[slot]];
      spans.add(TextSpan(text: exercise.code.substring(offset, match.start)));
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: ActionChip(
            label: Text(label ?? 'lacuna ${slots.indexOf(slot) + 1}'),
            labelStyle: TextStyle(
              color: label == null ? context.muted : context.ink,
              fontFamily: 'monospace',
            ),
            backgroundColor: slot == active || label != null
                ? context.accentSurface
                : context.surface,
            disabledColor: label == null
                ? context.surface
                : context.accentSurface,
            side: BorderSide(
              color: slot == active ? context.mint : context.border,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
            onPressed: enabled
                ? () {
                    setState(() => _activeSlot = slot);
                    if (label != null) {
                      widget.onChanged({...slotValues}..remove(slot));
                    }
                  }
                : null,
          ),
        ),
      );
      offset = match.end;
    }
    spans.add(TextSpan(text: exercise.code.substring(offset)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: codeBackground,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.border),
          ),
          child: Text.rich(
            TextSpan(children: spans),
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              color: codeForeground,
            ),
          ),
        ),
        const SizedBox(height: 14),
        const _SectionLabel('Banco de tokens'),
        Wrap(
          spacing: 7,
          runSpacing: 5,
          children: [
            for (final token in tokens)
              ActionChip(
                label: Text(token['text'] as String),
                labelStyle: TextStyle(
                  fontFamily: 'monospace',
                  color: slotValues.containsValue(token['id'])
                      ? context.muted
                      : context.ink,
                ),
                backgroundColor: context.surface,
                disabledColor: context.surface,
                side: BorderSide(color: context.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
                onPressed:
                    enabled &&
                        active != null &&
                        !slotValues.containsValue(token['id'])
                    ? () {
                        setState(() => _activeSlot = null);
                        widget.onChanged({
                          ...slotValues,
                          active: token['id'] as String,
                        });
                      }
                    : null,
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildMemory(BuildContext context) {
    final run = MemoryRun.replay(exercise.scene, sequence);
    final structure = exercise.scene['structure'] as String;
    final scene = exercise.scene;
    final actions = (scene['actions'] as List).cast<Json>();
    final values = run.values;
    final ordered = structure == 'stack' || structure == 'call_stack'
        ? values.reversed.toList()
        : values;
    final hasNodes = run.nodes.isNotEmpty;
    final isQueue = structure == 'queue';
    if (structure == 'stack') {
      return _buildStackSimulator(context, run, ordered, actions);
    }
    final diagram = hasNodes
        ? _linkedListDiagram(context, run)
        : structure == 'call_stack' && scene['function'] == 'fatorial'
        ? _factorialStack(context, run, ordered)
        : isQueue && run.capacity != null
        ? _circularQueue(context, run)
        : isQueue
        ? _QueueLine(values: values)
        : _memoryDiagram(context, structure, ordered);
    final lastAction = sequence.isEmpty
        ? null
        : actions.cast<Json?>().firstWhere(
            (action) => action?['id'] == sequence.last,
            orElse: () => null,
          );
    final javaLine = _memoryJavaLine(structure, lastAction, run);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                lastAction == null ? 'ESTADO INICIAL' : 'ESTADO ATUALIZADO',
                style: TextStyle(
                  color: context.muted,
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w700,
                  letterSpacing: .4,
                ),
              ),
              const SizedBox(height: 14),
              if (isQueue)
                diagram
              else
                AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  child: KeyedSubtree(
                    key: ValueKey((
                      structure,
                      run.head,
                      ordered.join(','),
                      sequence.length,
                      run.status,
                    )),
                    child: diagram,
                  ),
                ),
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(run.status, textAlign: TextAlign.center),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _stackJavaLine(context, javaLine),
        const SizedBox(height: 10),
        ..._memoryControls(actions, undoLabel: 'Desfazer'),
      ],
    );
  }

  String _memoryJavaLine(String structure, Json? action, MemoryRun run) {
    final op = action?['op'] as String?;
    final value = action?['value'];
    if (op == null) {
      return switch (structure) {
        'queue' => 'Queue<Integer> fila = new ArrayDeque<>();',
        'linked_list' => 'No head = null;',
        'call_stack' => 'int resultado = fatorial(3);',
        _ => 'Estrutura<Integer> dados = new Estrutura<>();',
      };
    }
    if (op == 'push') return 'pilha.push($value);';
    if (op == 'pop') return 'Integer removido = pilha.pop();';
    if (op == 'peek') {
      return structure == 'queue'
          ? 'Integer inicio = fila.peek();'
          : 'Integer topo = pilha.peek();';
    }
    if (op == 'enqueue') return 'fila.add($value);';
    if (op == 'dequeue') {
      return 'Integer removido = fila.remove();';
    }
    if (op == 'inserirInicio') return 'lista.inserirInicio($value);';
    if (op == 'inserirFim') return 'lista.inserirFim($value);';
    if (op == 'removerInicio') {
      return 'Integer removido = lista.removerInicio();';
    }
    if (op == 'setHead') return 'head = ${action!['target']};';
    if (op == 'setNext') {
      return '${action!['node']}.prox = ${action['target']};';
    }
    if (op == 'startCursor') return 'No atual = head;';
    if (op == 'advanceCursor') return 'atual = atual.prox;';
    if (op == 'call') return 'int parcial = fatorial($value);';
    if (op == 'return') {
      return 'return ${run.returns.lastOrNull ?? 'resultado'};';
    }
    return '/* $op */';
  }

  List<Widget> _memoryControls(
    List<Json> actions, {
    required String undoLabel,
  }) => [
    Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        for (final action in actions)
          OutlinedButton(
            onPressed: enabled && sequence.length < 32
                ? () => widget.onChanged([...sequence, action['id'] as String])
                : null,
            child: Text(_memoryActionLabel(action)),
          ),
      ],
    ),
    Wrap(
      spacing: 12,
      children: [
        TextButton(
          onPressed: enabled && sequence.isNotEmpty
              ? () => widget.onChanged(sequence.sublist(0, sequence.length - 1))
              : null,
          child: Text(undoLabel),
        ),
        TextButton(
          onPressed: enabled && sequence.isNotEmpty
              ? () => widget.onChanged(<String>[])
              : null,
          child: const Text('Reiniciar'),
        ),
      ],
    ),
  ];

  Widget _buildStackSimulator(
    BuildContext context,
    MemoryRun run,
    List<int> topFirst,
    List<Json> actions,
  ) {
    final actionById = {
      for (final action in actions) action['id'] as String: action,
    };
    final lastAction = sequence.isEmpty ? null : actionById[sequence.last];
    final operation = lastAction?['op'];
    final line = switch (operation) {
      'push' => 'pilha.push(${lastAction!['value']});',
      'pop' => 'Integer removido = pilha.pop();',
      'peek' => 'Integer topo = pilha.peek();',
      _ =>
        topFirst.isEmpty
            ? 'Deque<Integer> pilha = new ArrayDeque<>();'
            : 'pilha.push(${topFirst.first});',
    };
    final returned = run.returns.lastOrNull;
    final showReturn =
        operation == 'peek' || operation == 'pop' && returned != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                lastAction == null
                    ? 'ESTADO INICIAL'
                    : 'ESTADO APÓS A OPERAÇÃO',
                style: TextStyle(
                  color: context.muted,
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w700,
                  letterSpacing: .4,
                ),
              ),
              const SizedBox(height: 18),
              Semantics(
                liveRegion: true,
                label: topFirst.isEmpty
                    ? 'Pilha vazia'
                    : 'Pilha com ${topFirst.length} elementos. Topo ${topFirst.first}',
                child: Column(
                  children: [
                    if (topFirst.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'Pilha vazia',
                          style: TextStyle(color: context.muted),
                        ),
                      )
                    else
                      for (final (index, value) in topFirst.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 145,
                                child: index == 0
                                    ? Row(
                                        children: [
                                          Text(
                                            'topo',
                                            style: TextStyle(
                                              color: context.mint,
                                              fontFamily: 'monospace',
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          SizedBox(width: 8),
                                          Expanded(
                                            child: Divider(
                                              color: context.mint,
                                              thickness: 2,
                                            ),
                                          ),
                                          Icon(
                                            Icons.arrow_forward,
                                            color: context.mint,
                                            size: 19,
                                          ),
                                        ],
                                      )
                                    : const SizedBox.shrink(),
                              ),
                              Expanded(
                                child: Container(
                                  constraints: const BoxConstraints(
                                    minHeight: 58,
                                  ),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: index == 0
                                        ? context.accentSurface
                                        : context.background,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: index == 0
                                          ? context.mint
                                          : context.border,
                                    ),
                                  ),
                                  child: Text(
                                    '$value',
                                    style: TextStyle(
                                      color: index == 0
                                          ? context.mint
                                          : context.ink,
                                      fontSize: 24,
                                      fontFamily: 'monospace',
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    const SizedBox(height: 3),
                    Text('base', style: TextStyle(color: context.muted)),
                  ],
                ),
              ),
              if (showReturn)
                Container(
                  margin: const EdgeInsets.only(top: 18),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: context.background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Retornado',
                          style: TextStyle(color: context.muted),
                        ),
                      ),
                      Text(
                        returned?.toString() ?? 'null',
                        style: TextStyle(
                          color: context.amber,
                          fontSize: 19,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _stackJavaLine(context, line),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: context.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.border),
          ),
          child: Semantics(
            liveRegion: true,
            child: Text(
              run.status,
              style: const TextStyle(fontSize: 15, height: 1.4),
            ),
          ),
        ),
        const SizedBox(height: 14),
        ..._memoryControls(actions, undoLabel: 'Voltar um passo'),
      ],
    );
  }

  Widget _stackJavaLine(BuildContext context, String code) => Container(
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
    decoration: BoxDecoration(
      color: codeBackground,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: context.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'JAVA',
          style: TextStyle(color: codeForeground, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: codeBackground,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Row(
            children: [
              const Text(
                '1',
                style: TextStyle(
                  color: codeForeground,
                  fontFamily: 'monospace',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Text(
                    code,
                    style: const TextStyle(
                      color: codeForeground,
                      fontFamily: 'monospace',
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  String _memoryActionLabel(Json action) {
    final op = action['op'] as String;
    final value = action['value'];
    if (op == 'call' && exercise.scene['function'] == 'fatorial') {
      return 'fatorial($value)';
    }
    if (op == 'return' && exercise.scene['function'] == 'fatorial') {
      return 'Retornar';
    }
    if (op == 'setHead') return 'head → ${action['target']}';
    if (op == 'setNext') {
      return '${action['node']}.prox ← ${action['target']}';
    }
    if (op == 'startCursor') return 'atual ← head';
    if (op == 'advanceCursor') return 'atual ← atual.prox';
    return value == null ? '$op()' : '$op($value)';
  }

  Widget _memoryDiagram(
    BuildContext context,
    String structure,
    List<int> values,
  ) {
    final callStack = structure == 'call_stack';
    final linked = structure == 'linked_list';
    if (values.isEmpty) {
      return Text(
        linked ? 'head → null' : 'Estrutura vazia',
        style: TextStyle(color: context.muted),
      );
    }
    final shown = values.take(6).toList(growable: false);
    if (structure == 'stack' || callStack) {
      return Column(
        children: [
          for (final (index, value) in shown.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: _memoryBlock(
                context,
                callStack ? 'quadro n=$value' : '$value',
                label: index == 0
                    ? (callStack ? 'chamada atual' : 'topo')
                    : null,
              ),
            ),
          if (shown.length < values.length)
            Text('+${values.length - shown.length} na base'),
        ],
      );
    }
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 5,
      runSpacing: 6,
      children: [
        for (final (index, value) in shown.indexed) ...[
          _memoryBlock(
            context,
            '$value',
            label: index == 0
                ? linked
                      ? 'head'
                      : (values.length == 1 ? 'início / fim' : 'início')
                : !linked && index == values.length - 1
                ? 'fim'
                : null,
          ),
          if (index < shown.length - 1)
            Text(
              '→',
              semanticsLabel: linked ? 'next' : 'seguinte',
              style: TextStyle(
                color: context.mint,
                fontWeight: FontWeight.w900,
              ),
            ),
        ],
        if (shown.length < values.length)
          Text('… +${values.length - shown.length}')
        else if (linked)
          Text(
            '→ null',
            style: TextStyle(color: context.muted, fontFamily: 'monospace'),
          ),
      ],
    );
  }

  Widget _circularQueue(BuildContext context, MemoryRun run) {
    final cells = run.slots;
    final next = run.nextSlot;
    return Column(
      children: [
        Text(
          'Fila circular · capacidade ${cells.length}',
          style: TextStyle(color: context.muted),
        ),
        const SizedBox(height: 8),
        _QueueLine(values: run.values),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: Text('Slots físicos', style: TextStyle(color: context.muted)),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (index, value) in cells.indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: _memoryBlock(
                    context,
                    '[$index] ${value ?? '·'}',
                    label: switch ((index == run.head, index == next)) {
                      (true, true) => 'início / próximo fim',
                      (true, false) => 'início',
                      (false, true) => 'próximo fim',
                      _ => null,
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _factorialStack(
    BuildContext context,
    MemoryRun run,
    List<int> ordered,
  ) {
    final returns = run.returns;
    return Column(
      children: [
        Text('Pilha de chamadas', style: TextStyle(color: context.muted)),
        for (final (index, value) in ordered.indexed)
          _memoryBlock(
            context,
            'fatorial($value)',
            label: index == 0
                ? value <= 1
                      ? 'caso base · chamada atual'
                      : 'chamada atual'
                : value <= 1
                ? 'caso base'
                : 'aguardando retorno',
          ),
        if (ordered.isEmpty)
          Text(
            returns.isEmpty ? 'Aguardando a primeira chamada.' : 'Pilha vazia.',
          ),
        if (returns.isNotEmpty && returns.last != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Retorno real: ${returns.last}'),
          ),
      ],
    );
  }

  Widget _linkedListDiagram(BuildContext context, MemoryRun run) {
    final nodes = run.nodes;
    final linkedOrder = run.linkedOrder;
    final head = run.listHead;
    final cursor = run.cursor;
    final orderedIds = linkedOrder.map((node) => node.id).toSet();
    final detached = nodes.where((node) => !orderedIds.contains(node.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('head → $head', style: TextStyle(color: context.mint)),
        Text('atual → $cursor', style: TextStyle(color: context.amber)),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final node in linkedOrder) ...[
                _memoryBlock(
                  context,
                  '[${node.value} | ${node.next}]',
                  label: node.id == cursor
                      ? '${node.id} · atual'
                      : node.id == head
                      ? '${node.id} · head'
                      : node.id,
                  description: 'dado | prox',
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Text(
                    '${node.id} → ${node.next}',
                    style: TextStyle(color: context.mint, fontSize: 11),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (detached.isNotEmpty) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Nós desligados',
              style: TextStyle(color: context.muted),
            ),
          ),
          Wrap(
            spacing: 6,
            children: [
              for (final node in detached)
                _memoryBlock(
                  context,
                  '[${node.value} | ${node.next}]',
                  label: node.id == cursor ? '${node.id} · atual' : node.id,
                  description: 'dado | prox',
                ),
            ],
          ),
        ],
        if (head == 'null') const Text('head → null · lista vazia'),
      ],
    );
  }

  Widget _memoryBlock(
    BuildContext context,
    String value, {
    String? label,
    String? description,
  }) {
    return Container(
      constraints: const BoxConstraints(minWidth: 64, minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: label != null ? context.accentSurface : context.background,
        border: Border.all(
          color: label != null ? context.mint : context.border,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w800,
            ),
          ),
          if (label != null)
            Text(label, style: TextStyle(color: context.mint, fontSize: 11)),
          if (description != null)
            Text(
              description,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.muted, fontSize: 10),
            ),
        ],
      ),
    );
  }
}

class _QueueLine extends StatefulWidget {
  const _QueueLine({required this.values});

  final List<int> values;

  @override
  State<_QueueLine> createState() => _QueueLineState();
}

class _QueueLineState extends State<_QueueLine> {
  var _listKey = GlobalKey<AnimatedListState>();
  late var _items = widget.values.toList();

  Duration get _duration => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 240);

  @override
  void didUpdateWidget(covariant _QueueLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.values;
    if (listEquals(next, _items)) return;

    final list = _listKey.currentState;
    if (list != null &&
        next.length == _items.length + 1 &&
        listEquals(next.sublist(0, _items.length), _items)) {
      _items.add(next.last);
      list.insertItem(_items.length - 1, duration: _duration);
    } else if (list != null &&
        _items.length == next.length + 1 &&
        listEquals(_items.sublist(1), next)) {
      final removed = _items.removeAt(0);
      list.removeItem(
        0,
        (_, animation) => _cell(context, removed, animation, entering: false),
        duration: _duration,
      );
    } else {
      _items = next.toList();
      _listKey = GlobalKey<AnimatedListState>();
    }
  }

  Widget _cell(
    BuildContext context,
    int value,
    Animation<double> animation, {
    bool entering = true,
  }) {
    return SizeTransition(
      axis: Axis.horizontal,
      sizeFactor: animation,
      child: SlideTransition(
        position: animation.drive(
          Tween(begin: Offset(entering ? .5 : -.7, 0), end: Offset.zero),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Container(
            alignment: Alignment.center,
            constraints: const BoxConstraints(minWidth: 42),
            margin: const EdgeInsets.only(right: 5),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
            decoration: BoxDecoration(
              color: context.surface,
              border: Border.all(color: context.mint),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '$value',
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.textScalerOf(context).scale(22) + 34;
    return Row(
      children: [
        Text('INÍCIO', style: TextStyle(color: context.mint, fontSize: 10)),
        const SizedBox(width: 5),
        Expanded(
          child: SizedBox(
            height: height,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                if (_items.isEmpty)
                  Text('vazia', style: TextStyle(color: context.muted)),
                AnimatedList(
                  key: _listKey,
                  scrollDirection: Axis.horizontal,
                  initialItemCount: _items.length,
                  itemBuilder: (_, index, animation) =>
                      _cell(context, _items[index], animation),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 5),
        Text('FIM', style: TextStyle(color: context.mint, fontSize: 10)),
      ],
    );
  }
}

class _MemoryChoice extends StatelessWidget {
  const _MemoryChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label == 'null' ? 'null, nenhuma referência' : label,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 44),
          backgroundColor: selected ? context.accentSurface : context.surface,
          side: BorderSide(color: selected ? context.mint : context.border),
          foregroundColor: context.ink,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
        child: Text(label, style: const TextStyle(fontFamily: 'monospace')),
      ),
    );
  }
}

class _ArrayCell extends StatelessWidget {
  const _ArrayCell({
    super.key,
    required this.index,
    required this.value,
    required this.range,
    required this.selected,
    required this.emphasized,
    required this.onTap,
  });

  final int index;
  final int value;
  final bool range;
  final bool selected;
  final bool emphasized;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final active = selected || emphasized;
    final accent = selected ? context.amber : context.mint;
    return Semantics(
      button: onTap != null,
      selected: active,
      label: 'Índice $index, valor $value',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
          decoration: BoxDecoration(
            color: active
                ? context.accentSurface
                : range
                ? context.accentSurface
                : context.surface,
            border: Border.all(
              color: active
                  ? accent
                  : range
                  ? context.mint
                  : context.border,
              width: active ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '[$index]',
                style: TextStyle(color: context.muted, fontSize: 11),
              ),
              Text(
                value.toString(),
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    this.marker,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final String? marker;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            minimumSize: const Size(48, 54),
            side: BorderSide(color: selected ? context.mint : context.border),
            backgroundColor: selected ? context.accentSurface : context.surface,
            foregroundColor: context.ink,
            disabledForegroundColor: context.muted,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Row(
            children: [
              if (marker != null) ...[
                ExcludeSemantics(
                  child: Text(
                    marker!,
                    style: TextStyle(
                      color: selected ? context.mint : context.muted,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontFamily: 'monospace', height: 1.2),
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 8),
                Icon(Icons.check_circle_outline, size: 19, color: context.mint),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: TextStyle(color: context.muted, fontWeight: FontWeight.w700),
      ),
    );
  }
}
