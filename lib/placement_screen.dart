import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'coffee_lives.dart';
import 'course_store.dart';
import 'exercise_view.dart';
import 'lesson_content.dart';
import 'theme.dart';

/// Offline placement assessment used to unlock a later world without marking
/// its prerequisite lessons as completed or awarding their XP.
class PlacementScreen extends StatefulWidget {
  const PlacementScreen({
    super.key,
    required this.store,
    required this.targetWorldId,
    required this.targetWorldTitle,
    this.proficiency = false,
  });

  final CourseStore store;
  final String targetWorldId;
  final String targetWorldTitle;
  final bool proficiency;

  @override
  State<PlacementScreen> createState() => _PlacementScreenState();
}

class _PlacementQuestion {
  const _PlacementQuestion(this.lesson, this.exercise);

  final LessonContent lesson;
  final Exercise exercise;
}

class _PlacementScreenState extends State<PlacementScreen> {
  static const _startingLives = 5;
  late final List<_PlacementQuestion> _questions = _buildQuestions();
  int _index = 0;
  int _lives = _startingLives;
  Object? _response;
  bool? _correct;
  bool _busy = false;
  bool _finished = false;
  bool _failed = false;

  _PlacementQuestion get _current => _questions[_index];

  int? _worldNumber(String id) {
    const order = ['fundamentos', 'controle', 'poo', 'estaticas', 'ed1'];
    final index = order.indexOf(id);
    return index < 0 ? null : index + 1;
  }

  List<_PlacementQuestion> _buildQuestions() {
    final store = widget.store;
    final worlds = widget.proficiency
        ? {
            if (store.isWorldComplete(widget.targetWorldId))
              widget.targetWorldId,
          }
        : store
              .placementPrerequisites(widget.targetWorldId)
              .map((lesson) => lesson.worldId)
              .toSet();
    // One question from each assessed phase, including completed phases in
    // a world with outstanding placement prerequisites.
    final phases = store.lessons.where(
      (lesson) => worlds.contains(lesson.worldId),
    );
    final questions = <_PlacementQuestion>[
      for (final (phaseIndex, lesson) in phases.indexed)
        if (lesson.exercises.isNotEmpty)
          _PlacementQuestion(
            lesson,
            lesson.exercises[phaseIndex % lesson.exercises.length],
          ),
    ];
    // Five lives must leave a real chance of failure. Add a second pass across
    // prerequisite phases so short placement paths still contain at least 8
    // questions while keeping every phase represented.
    final usedExerciseIds = questions
        .map((question) => question.exercise.data['id'] as String)
        .toSet();
    for (final lesson in phases) {
      for (final exercise in lesson.exercises) {
        if (questions.length >= 8) break;
        final id = exercise.data['id'] as String;
        if (usedExerciseIds.add(id)) {
          questions.add(_PlacementQuestion(lesson, exercise));
        }
      }
      if (questions.length >= 8) break;
    }
    // Very small fixtures/catalogs can have fewer than eight unique exercises.
    // Repeat deterministically so five lives still represent a meaningful risk.
    final candidates = [
      for (final lesson in phases)
        for (final exercise in lesson.exercises)
          _PlacementQuestion(lesson, exercise),
    ];
    var candidate = 0;
    while (questions.isNotEmpty && questions.length < 8) {
      questions.add(candidates[candidate % candidates.length]);
      candidate++;
    }
    return List.unmodifiable(questions);
  }

  Future<void> _verify() async {
    if (_busy || _correct != null || _lives == 0) return;
    final correct = _current.exercise.isCorrect(_response);
    unawaited(
      correct ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact(),
    );
    setState(() {
      _busy = true;
      _correct = correct;
      if (!correct) _lives--;
    });
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (!mounted) return;
    setState(() => _busy = false);
    if (_lives == 0) {
      setState(() => _failed = true);
    }
  }

  Future<void> _continue() async {
    if (_busy || _correct != true || _lives <= 0) return;
    if (_index + 1 < _questions.length) {
      setState(() {
        _index++;
        _response = null;
        _correct = null;
      });
      return;
    }
    setState(() => _busy = true);
    try {
      if (widget.proficiency) {
        await widget.store.passProficiency(widget.targetWorldId);
      } else {
        await widget.store.passPlacement(widget.targetWorldId);
      }
      if (!mounted) return;
      setState(() {
        _finished = true;
        _busy = false;
      });
      unawaited(HapticFeedback.mediumImpact());
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível salvar o avanço. Tente novamente.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            key: const ValueKey('placement.close'),
            tooltip: 'Sair da prova',
            onPressed: _busy ? null : () => Navigator.maybePop(context),
            icon: const Icon(Icons.close_rounded),
          ),
          titleSpacing: 8,
          title: Text(
            widget.targetWorldTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: CoffeeLives(remaining: _lives, total: _startingLives),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: _questions.isEmpty
                  ? _buildEmpty()
                  : _finished
                  ? _buildSuccess()
                  : _failed
                  ? _buildFailure()
                  : _buildQuestion(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuestion() {
    final item = _current;
    final colors = Theme.of(context).colorScheme;
    final progress = (_index + (_correct == true ? 1 : 0)) / _questions.length;
    final worldNumber = _worldNumber(item.lesson.worldId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    color: context.mint,
                    backgroundColor: colors.outline,
                    minHeight: 7,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${_index + 1}/${_questions.length}',
                style: TextStyle(
                  color: context.muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colors.outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.auto_stories_outlined,
                      size: 17,
                      color: context.amber,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'MUNDO ${worldNumber ?? item.lesson.worldId} · ${item.lesson.title}',
                        style: TextStyle(
                          color: context.amber,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .35,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  item.exercise.prompt,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            key: ValueKey('placement.question.$_index'),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ExerciseView(
              key: ValueKey(
                '${item.lesson.id}/${item.exercise.data['id']}/placement',
              ),
              exercise: item.exercise,
              response: _response,
              enabled: !_busy && _correct != true && !_failed,
              onChanged: (value) => setState(() {
                _response = value;
                _correct = null;
              }),
            ),
          ),
        ),
        _buildFooter(item.exercise),
      ],
    );
  }

  Widget _buildFooter(Exercise exercise) {
    final colors = Theme.of(context).colorScheme;
    final label = _correct == true
        ? _index + 1 == _questions.length
              ? 'Concluir prova'
              : 'Próxima questão'
        : 'Verificar';
    final canVerify =
        _correct == null && exercise.canVerify(_response) && !_busy;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(top: BorderSide(color: colors.outline)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_correct != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Semantics(
                  liveRegion: true,
                  child: Row(
                    children: [
                      Icon(
                        _correct!
                            ? Icons.emoji_events_outlined
                            : Icons.info_outline,
                        color: _correct! ? context.mint : colors.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${_correct! ? 'Correto!' : 'Um café a menos.'} ${exercise.feedback[_correct! ? 'correct' : 'retry']}'
                          '${_correct! ? '\n${widget.store.xp} XP acumulados' : ''}',
                          style: TextStyle(
                            color: _correct! ? context.mint : colors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            FilledButton(
              key: const ValueKey('placement.verify'),
              onPressed: _busy
                  ? null
                  : _correct == true
                  ? _continue
                  : _failed
                  ? null
                  : canVerify
                  ? _verify
                  : null,
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuccess() => _resultPanel(
    icon: Icons.emoji_events_rounded,
    color: context.amber,
    title: widget.proficiency
        ? 'Prova final concluída!'
        : 'Nivelamento aprovado!',
    description: widget.proficiency
        ? 'Você demonstrou proficiência em ${widget.targetWorldTitle}.'
        : 'O acesso a ${widget.targetWorldTitle} foi liberado. As fases anteriores continuam disponíveis para revisão.',
    buttonText: 'Continuar',
  );

  Widget _buildFailure() => _resultPanel(
    icon: Icons.local_cafe_outlined,
    color: context.amber,
    title: 'Seus cafés acabaram',
    description:
        'Revise os Cartões de Bolso das fases e tente a prova de novo quando estiver pronto.',
    buttonText: 'Voltar à trilha',
    secondaryButtonText: 'Tentar novamente',
    onSecondaryPressed: _restart,
  );

  Widget _buildEmpty() => _resultPanel(
    icon: Icons.check_circle_outline_rounded,
    color: context.mint,
    title: 'Você já pode avançar',
    description: 'Não há fases pendentes antes deste mundo.',
    buttonText: 'Voltar à trilha',
  );

  Widget _resultPanel({
    required IconData icon,
    required Color color,
    required String title,
    required String description,
    required String buttonText,
    String? secondaryButtonText,
    VoidCallback? onSecondaryPressed,
  }) => Padding(
    padding: const EdgeInsets.all(24),
    child: Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: .12),
                border: Border.all(
                  color: color.withValues(alpha: .45),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: .12),
                    blurRadius: 24,
                    spreadRadius: 3,
                  ),
                ],
              ),
              child: Icon(icon, size: 58, color: color),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            Text(
              description,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (_finished) ...[
              const SizedBox(height: 8),
              const Text('Troféu guardado em Conquistas'),
              Text(
                '${widget.store.xp} XP acumulados',
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.pop(context, _finished),
              child: Text(buttonText),
            ),
            if (secondaryButtonText != null) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: onSecondaryPressed,
                child: Text(secondaryButtonText),
              ),
            ],
          ],
        ),
      ),
    ),
  );

  void _restart() {
    setState(() {
      _index = 0;
      _lives = _startingLives;
      _response = null;
      _correct = null;
      _failed = false;
    });
  }
}
