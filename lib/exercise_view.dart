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
        border: Border.all(color: border),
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
                  style: TextStyle(color: span.$1.isOdd ? amber : null),
                ),
            ],
          ),
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 13,
            height: 1.45,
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
          for (final option in exercise.entries('options'))
            _Choice(
              label: option['text'] as String,
              selected: widget.response == option['id'],
              onTap: enabled ? () => widget.onChanged(option['id']) : null,
            ),
        ],
      ),
      ExerciseType.parsons => _buildParsons(),
      ExerciseType.fillBlank => _buildFill(),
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
      ExerciseType.memory => _buildMemory(),
      ExerciseType.variables => _buildVariables(),
    };
  }

  Widget _buildVariables() {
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
                _memoryBlock(entry.value ?? '—', label: entry.key),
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

  Widget _buildParsons() {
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
                  border: Border(bottom: BorderSide(color: border)),
                ),
                child: SizedBox(
                  height: 28,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(color: muted, fontSize: 12),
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

  Widget _buildFill() {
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
            backgroundColor: slot == active ? const Color(0xFF165143) : surface,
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
            border: Border.all(color: border),
          ),
          child: Text.rich(
            TextSpan(children: spans),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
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

  Widget _buildMemory() {
    final run = MemoryRun.replay(exercise.scene, sequence);
    final structure = exercise.scene['structure'] as String;
    final values = run.values;
    final ordered = structure == 'stack' || structure == 'call_stack'
        ? values.reversed.toList()
        : values;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: codeBackground,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                child: KeyedSubtree(
                  key: ValueKey((structure, run.head, ordered.join(','))),
                  child: run.capacity == null
                      ? _memoryDiagram(structure, ordered)
                      : _circularQueue(run),
                ),
              ),
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(run.status, textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final action
                in (exercise.scene['actions'] as List).cast<Json>())
              OutlinedButton(
                onPressed: enabled && sequence.length < 32
                    ? () => widget.onChanged([
                        ...sequence,
                        action['id'] as String,
                      ])
                    : null,
                child: Text("${action['op']}(${action['value'] ?? ''})"),
              ),
          ],
        ),
        Wrap(
          spacing: 12,
          children: [
            TextButton(
              onPressed: enabled && sequence.isNotEmpty
                  ? () => widget.onChanged(
                      sequence.sublist(0, sequence.length - 1),
                    )
                  : null,
              child: const Text('Desfazer'),
            ),
            TextButton(
              onPressed: enabled && sequence.isNotEmpty
                  ? () => widget.onChanged(<String>[])
                  : null,
              child: const Text('Reiniciar'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _memoryDiagram(String structure, List<int> values) {
    final callStack = structure == 'call_stack';
    final linked = structure == 'linked_list';
    if (values.isEmpty) {
      return Text(
        linked ? 'head → null' : 'Estrutura vazia',
        style: const TextStyle(color: muted),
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
              style: const TextStyle(color: mint, fontWeight: FontWeight.w900),
            ),
        ],
        if (shown.length < values.length)
          Text('… +${values.length - shown.length}')
        else if (linked)
          const Text(
            '→ null',
            style: TextStyle(color: muted, fontFamily: 'monospace'),
          ),
      ],
    );
  }

  Widget _circularQueue(MemoryRun run) {
    final cells = run.slots;
    final next = (run.head + run.values.length) % cells.length;
    return Column(
      children: [
        Text(
          'Fila circular · capacidade ${cells.length}',
          style: const TextStyle(color: muted),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 5,
          runSpacing: 5,
          alignment: WrapAlignment.center,
          children: [
            for (final (index, value) in cells.indexed)
              _memoryBlock(
                '[$index] ${value ?? '·'}',
                label: switch ((index == run.head, index == next)) {
                  (true, true) => 'frente / fim',
                  (true, false) => 'frente',
                  (false, true) => 'próximo fim',
                  _ => null,
                },
              ),
          ],
        ),
      ],
    );
  }

  Widget _memoryBlock(String value, {String? label}) {
    return Container(
      constraints: const BoxConstraints(minWidth: 56),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: label != null ? const Color(0xFF165143) : surface,
        border: Border.all(color: label != null ? mint : border),
        borderRadius: BorderRadius.circular(6),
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
            Text(label, style: const TextStyle(color: mint, fontSize: 11)),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        selected: selected,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            minimumSize: const Size(48, 48),
            side: BorderSide(color: selected ? mint : border),
            backgroundColor: selected ? const Color(0xFF173C35) : surface,
            foregroundColor: Theme.of(context).colorScheme.onSurface,
            disabledForegroundColor: muted,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text(
            label,
            style: const TextStyle(fontFamily: 'monospace', height: 1.2),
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
        style: const TextStyle(color: muted, fontWeight: FontWeight.w700),
      ),
    );
  }
}
