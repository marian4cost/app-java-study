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
      ExerciseType.memory => _buildStack(),
    };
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

  Widget _buildStack() {
    final run = StackRun.replay(exercise.scene, sequence);
    final full = sequence.length >= 32;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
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
                duration: reducedMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                transitionBuilder: (child, animation) =>
                    SizeTransition(sizeFactor: animation, child: child),
                child: Column(
                  key: ValueKey(run.values.join(',')),
                  children: [
                    if (run.values.isEmpty)
                      const Text('Pilha vazia', style: TextStyle(color: muted)),
                    for (final (i, value)
                        in run.values.reversed.take(6).indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 82,
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              decoration: BoxDecoration(
                                color: i == 0
                                    ? const Color(0xFF165143)
                                    : surface,
                                border: Border.all(
                                  color: i == 0 ? mint : border,
                                ),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '$value',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (i == 0)
                              const Padding(
                                padding: EdgeInsets.only(left: 8),
                                child: Text(
                                  '← topo',
                                  style: TextStyle(color: mint),
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (run.values.length > 6)
                      Text('+${run.values.length - 6} na base'),
                  ],
                ),
              ),
              const SizedBox(height: 6),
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
                onPressed: enabled && !full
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
