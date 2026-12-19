import 'package:flutter/material.dart';

import 'exercise_view.dart';
import 'lesson_content.dart';
import 'theme.dart';

Future<bool?> openExerciseRecovery(
  BuildContext context, {
  required LessonContent lesson,
  required Exercise exercise,
  Json? coaching,
  String? diagnosis,
}) => Navigator.of(context).push<bool>(
  MaterialPageRoute(
    builder: (_) => _ExerciseRecovery(
      lesson: lesson,
      exercise: exercise,
      coaching: coaching ?? exercise.coaching,
      diagnosis: diagnosis,
    ),
  ),
);

class ExerciseHeading extends StatelessWidget {
  const ExerciseHeading({
    super.key,
    required this.label,
    required this.prompt,
    this.reference,
  });

  final String label;
  final String prompt;
  final VoidCallback? reference;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: context.mint,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (reference != null)
              TextButton.icon(
                onPressed: reference,
                icon: const Icon(Icons.menu_book_outlined, size: 17),
                label: const Text('Aprender'),
              ),
          ],
        ),
        const SizedBox(height: 5),
        Semantics(
          header: true,
          child: Text(
            prompt,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.22,
            ),
          ),
        ),
      ],
    ),
  );
}

class ExerciseFeedback extends StatelessWidget {
  const ExerciseFeedback({
    super.key,
    required this.correct,
    this.detail,
    this.xp,
  });

  final bool correct;
  final String? detail;
  final int? xp;

  @override
  Widget build(BuildContext context) {
    final accent = correct ? context.successInk : context.errorColor;
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              correct ? Icons.emoji_events_outlined : Icons.menu_book_outlined,
              color: accent,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  correct ? 'Resposta correta' : 'Vamos revisar o conceito',
                  style: TextStyle(color: accent, fontWeight: FontWeight.w800),
                ),
                if (detail != null && detail!.isNotEmpty)
                  Text(detail!, style: TextStyle(color: context.muted)),
                if (xp != null)
                  Text(
                    '$xp XP acumulados',
                    style: TextStyle(color: context.muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseRecovery extends StatefulWidget {
  const _ExerciseRecovery({
    required this.lesson,
    required this.exercise,
    required this.coaching,
    required this.diagnosis,
  });

  final LessonContent lesson;
  final Exercise exercise;
  final Json? coaching;
  final String? diagnosis;

  @override
  State<_ExerciseRecovery> createState() => _ExerciseRecoveryState();
}

class _ExerciseRecoveryState extends State<_ExerciseRecovery> {
  final _scroll = ScrollController();
  bool _practicing = false;
  bool _revisit = false;
  bool? _correct;
  int? _selected;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final original = widget.exercise;
    final example = widget.lesson.cards.first;
    final teaching = widget.coaching;
    final transfer = teaching?['transfer'] as Json?;
    final options = (transfer?['options'] as List?)?.cast<String>() ?? [];
    final transferPrompt = (transfer?['prompt'] as String? ?? '').split('\n');
    final exampleOutput = (teaching?['output'] ?? example['stdout']) as String;
    final label = !_practicing
        ? transfer == null
              ? 'Voltar à prática'
              : _revisit
              ? 'Tentar a aplicação novamente'
              : 'Aplicar em outro exemplo'
        : _correct == true
        ? 'Continuar'
        : _correct == false
        ? 'Rever o exemplo'
        : 'Conferir resposta';
    return Scaffold(
      appBar: AppBar(title: const Text('Revisão guiada')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    children: [
                      ExerciseHeading(
                        label: _practicing
                            ? 'Aplicação · 2 de 2'
                            : 'Exemplo resolvido · 1 de 2',
                        prompt: _practicing
                            ? transferPrompt.first
                            : (teaching?['title'] ?? example['title'])
                                  as String,
                      ),
                      if (!_practicing) ...[
                        if (widget.diagnosis case final diagnosis?) ...[
                          Text(
                            diagnosis,
                            style: TextStyle(
                              color: context.errorColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        Text(
                          (teaching?['explanation'] ??
                                  original.feedback['retry'])
                              as String,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 14),
                        CodePanel(
                          code:
                              (teaching?['code'] ?? example['code']) as String,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Saída',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(color: context.muted),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          exampleOutput.isEmpty ? 'Sem saída' : exampleOutput,
                          style: const TextStyle(fontFamily: 'monospace'),
                        ),
                      ] else ...[
                        if (transferPrompt.length > 1) ...[
                          CodePanel(code: transferPrompt.skip(1).join('\n')),
                          const SizedBox(height: 12),
                        ],
                        for (final (i, choice) in options.indexed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Semantics(
                              selected: _selected == i,
                              child: OutlinedButton(
                                onPressed: _correct != null
                                    ? null
                                    : () => setState(() => _selected = i),
                                style: OutlinedButton.styleFrom(
                                  alignment: Alignment.centerLeft,
                                  minimumSize: const Size(48, 52),
                                  backgroundColor: _selected == i
                                      ? context.accentSurface
                                      : null,
                                ),
                                child: Text(choice),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_correct != null) ...[
                        ExerciseFeedback(
                          correct: _correct!,
                          detail: _correct!
                              ? 'Você aplicou a regra a uma situação diferente.'
                              : 'Reveja o exemplo e compare com esta situação.',
                        ),
                        const SizedBox(height: 8),
                      ],
                      FilledButton(
                        onPressed: _practicing && _selected == null
                            ? null
                            : () {
                                if ((!_practicing && transfer == null) ||
                                    _correct == true) {
                                  Navigator.pop(context, _correct == true);
                                  return;
                                }
                                if (_scroll.hasClients) _scroll.jumpTo(0);
                                setState(() {
                                  if (!_practicing) {
                                    _practicing = true;
                                  } else if (_correct == false) {
                                    _practicing = false;
                                    _revisit = true;
                                    _correct = null;
                                    _selected = null;
                                  } else {
                                    _correct = _selected == transfer!['answer'];
                                  }
                                });
                              },
                        child: Text(label),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
