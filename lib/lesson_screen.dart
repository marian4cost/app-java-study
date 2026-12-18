import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'coffee_lives.dart';
import 'course_store.dart';
import 'exercise_view.dart';
import 'lesson_content.dart';
import 'theme.dart';

class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.content, required this.store});

  final LessonContent content;
  final CourseStore store;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  final _scroll = ScrollController();
  final _missed = <int>[];
  bool _practicing = false;
  bool _busy = false;
  int _card = 0;
  int _frameIndex = 0;
  int _position = 0;
  int? _earned;
  Object? _response;
  bool? _correct;
  static const _startingLives = 5;
  int _lives = _startingLives;
  bool _lifeDialogOpen = false;
  bool _reviewOnly = false;
  bool _previewingTheory = false;

  bool get _showingTheory => !_practicing || _previewingTheory;

  LessonContent get _lesson => widget.content;
  int get _count => _lesson.exercises.length;
  bool get _reviewing => _position == _count;
  int get _index => _reviewing ? _missed.first : _position;
  Exercise get _exercise => _lesson.exercises[_index];
  List<String> get _currentFrames {
    final frames = _lesson.cards[_card]['frames'] as List?;
    return frames?.cast<String>() ?? const [];
  }

  @override
  void initState() {
    super.initState();
    final stored = widget.store.draft(_lesson);
    if (stored == null) return;
    final draft = jsonDecode(stored) as Json;
    _card = draft['card'] as int? ?? 0;
    final savedFrame = draft['frameIndex'] as int? ?? 0;
    _frameIndex = savedFrame < _currentFrames.length ? savedFrame : 0;
    _position = draft['position'] as int? ?? 0;
    _practicing = draft['practicing'] as bool? ?? false;
    _missed.addAll((draft['missed'] as List? ?? const []).cast<int>());
    if (_practicing) _response = draft['response'];
    if (_practicing) _correct = draft['correct'] as bool?;
    _lives =
        widget.store.lives(_lesson) ?? draft['lives'] as int? ?? _startingLives;
    if (_lives == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showLifeDialog());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _saveDraft() => widget.store.saveDraft(
    _lesson,
    jsonEncode({
      'card': _card,
      'frameIndex': _frameIndex,
      'position': _position,
      'practicing': _practicing,
      'missed': _missed,
      'response': _response,
      'correct': _correct,
      'lives': _lives,
    }),
    lives: _lives,
  );

  void _moveToTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _advanceTheory({bool skip = false}) {
    if (!skip &&
        _currentFrames.isNotEmpty &&
        _frameIndex + 1 < _currentFrames.length) {
      setState(() => _frameIndex++);
      unawaited(_saveDraft());
      return;
    }
    _frameIndex = 0;
    if (_previewingTheory && (skip || _card + 1 == _lesson.cards.length)) {
      _moveToTop();
      setState(() => _previewingTheory = false);
      return;
    }
    if (_reviewOnly && !skip && _card + 1 == _lesson.cards.length) {
      setState(() {
        _reviewOnly = false;
        _practicing = true;
      });
      unawaited(_showLifeDialog());
      return;
    }
    _moveToTop();
    setState(() {
      if (!_reviewOnly && (skip || _card + 1 == _lesson.cards.length)) {
        _practicing = true;
      } else {
        _card = (_card + 1) % _lesson.cards.length;
      }
    });
    unawaited(_saveDraft());
  }

  Future<void> _verify() async {
    if (_busy || _correct != null || _lives == 0) return;
    final correct = _exercise.isCorrect(_response);
    final exercise = _exercise;
    final registerReview = _practicing && !_reviewOnly && !_reviewing;
    unawaited(
      correct ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact(),
    );
    final failedIndex = _index;
    final missed = [..._missed];
    if (!correct) {
      if (!_reviewing && !missed.contains(failedIndex)) missed.add(failedIndex);
      _lives = (_lives - 1).clamp(0, _startingLives);
    }
    setState(() {
      _busy = true;
      _correct = correct;
      _missed
        ..clear()
        ..addAll(missed);
    });
    try {
      await _saveDraft();
      if (registerReview) {
        await widget.store.recordReviewAttempt(
          _lesson,
          exercise,
          correct: correct,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!correct && _lives == 0 && mounted) await _showLifeDialog();
  }

  Future<void> _advanceExercise() async {
    if (_busy || _correct == null) return;
    final missed = [..._missed];
    var position = _position;
    if (_reviewing) {
      if (_correct == true) {
        missed.removeAt(0);
      } else {
        missed.add(missed.removeAt(0));
      }
    } else {
      position++;
    }

    if (_correct == false && _lives == 0) return;

    if (_correct == false) {
      _moveToTop();
      setState(() {
        _position = position;
        _missed
          ..clear()
          ..addAll(missed);
        _correct = null;
        _response = null;
      });
      await _saveDraft();
      return;
    }

    if (position == _count && missed.isEmpty) {
      setState(() => _busy = true);
      final xp = await widget.store.complete(_lesson);
      if (!mounted) return;
      await widget.store.saveDraft(_lesson, null, lives: _startingLives);
      if (mounted) {
        setState(() {
          _earned = xp;
          _busy = false;
        });
      }
      return;
    }

    _moveToTop();
    setState(() {
      _position = position;
      _missed
        ..clear()
        ..addAll(missed);
      _correct = null;
      _response = null;
    });
    await _saveDraft();
  }

  Future<void> _showLifeDialog() async {
    if (!mounted || _lives > 0 || _lifeDialogOpen || _earned != null) return;
    _lifeDialogOpen = true;
    await _saveDraft();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => AlertDialog(
        icon: Icon(Icons.local_cafe_outlined, color: context.amber, size: 36),
        title: const Text('Seus cafés acabaram!'),
        content: Text(
          '${_exercise.feedback['retry']}\n\nRevise o Cartão de Bolso e tente novamente.',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialog);
              _moveToTop();
              setState(() {
                _reviewOnly = true;
                _practicing = false;
                _card = 0;
                _frameIndex = 0;
                _correct = null;
                _response = null;
              });
              unawaited(_saveDraft());
            },
            child: const Text('Revisar teoria da fase'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(dialog);
              await _restart();
            },
            child: const Text('Reiniciar lição'),
          ),
        ],
      ),
    );
    _lifeDialogOpen = false;
  }

  Future<void> _restart() async {
    _moveToTop();
    setState(() {
      _missed.clear();
      _practicing = false;
      _reviewOnly = false;
      _card = 0;
      _frameIndex = 0;
      _position = 0;
      _response = null;
      _correct = null;
      _lives = _startingLives;
    });
    await _saveDraft();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _earned == null) unawaited(_saveDraft());
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: 'Fechar lição',
            onPressed: _busy ? null : () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded),
          ),
          title: _earned == null ? _buildProgress() : const Text('Conclusão'),
          actions: [
            if (_earned == null && _showingTheory && !_reviewOnly)
              TextButton(
                onPressed: () => _advanceTheory(skip: true),
                child: Text('Praticar', style: TextStyle(color: context.amber)),
              ),
            Padding(
              padding: const EdgeInsets.only(right: 16, left: 5),
              child: CoffeeLives(remaining: _lives, total: _startingLives),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: _earned != null
                  ? _buildResult()
                  : Column(
                      children: [
                        Expanded(
                          child: ListView(
                            controller: _scroll,
                            padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                            children: [
                              _showingTheory
                                  ? _buildTheory()
                                  : _buildExercise(),
                            ],
                          ),
                        ),
                        _buildFooter(),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgress() {
    final value = _practicing
        ? (_position - _missed.length) / _count
        : _reviewOnly
        ? (_card + 1) / _lesson.cards.length
        : 0.0;
    final label = _reviewOnly
        ? 'Revisão · ${_card + 1} de ${_lesson.cards.length}'
        : !_practicing
        ? 'Teoria ${_card + 1} de ${_lesson.cards.length}'
        : _reviewing
        ? 'Reforço · ${_missed.length} restante${_missed.length == 1 ? '' : 's'}'
        : 'Exercício ${_index + 1} de $_count';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: context.muted,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LayoutBuilder(
            builder: (context, box) => Stack(
              children: [
                Container(height: 8, color: context.border),
                Container(
                  height: 8,
                  width: (box.maxWidth * value)
                      .clamp(8, box.maxWidth)
                      .toDouble(),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [context.mint, context.amber],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTheory() {
    final card = _lesson.cards[_card];
    final code = card['code'] as String;
    final text = card['text'] as String;
    final highlights = (card['highlights'] as List).cast<String>();
    final terms = RegExp(highlights.map(RegExp.escape).join('|'));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 15, 16, 17),
          decoration: BoxDecoration(
            color: context.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _lesson.title.toUpperCase(),
                style: TextStyle(
                  color: context.mint,
                  fontSize: 12,
                  letterSpacing: .7,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                card['title'] as String,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  height: 1.12,
                ),
              ),
              const SizedBox(height: 11),
              Text.rich(
                TextSpan(
                  children: [
                    for (final span
                        in text
                            .splitMapJoin(
                              terms,
                              onMatch: (match) => '\u0001${match[0]}\u0001',
                              onNonMatch: (segment) => segment,
                            )
                            .split('\u0001')
                            .indexed)
                      TextSpan(
                        text: span.$2,
                        style: span.$1.isOdd
                            ? TextStyle(
                                color: context.amber,
                                fontWeight: FontWeight.w800,
                              )
                            : null,
                      ),
                  ],
                ),
                style: const TextStyle(fontSize: 16, height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        Row(
          children: [
            Expanded(
              child: Text(
                'Java',
                style: TextStyle(
                  color: context.muted,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Copiar programa',
              icon: const Icon(Icons.copy_outlined, size: 20),
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: _lesson.program(code)),
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Programa Java copiado.')),
                  );
                }
              },
            ),
            IconButton(
              tooltip: 'Expandir programa',
              icon: const Icon(Icons.open_in_full_rounded, size: 20),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (dialog) => AlertDialog(
                  title: const Text('Programa Java'),
                  content: SingleChildScrollView(
                    child: CodePanel(code: _lesson.program(code)),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog),
                      child: const Text('Fechar'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        CodePanel(code: code),
        const SizedBox(height: 12),
        Text(
          'Saída esperada',
          style: TextStyle(color: context.muted, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        DecoratedBox(
          decoration: BoxDecoration(
            color: codeBackground,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              (card['stdout'] as String).trimRight(),
              style: const TextStyle(
                fontFamily: 'monospace',
                color: codeForeground,
              ),
            ),
          ),
        ),
        if (_currentFrames.isNotEmpty) _buildTrace(_currentFrames),
        if (_lesson.setup['stdin'] is String) ...[
          const SizedBox(height: 12),
          Text(
            'Entrada do programa',
            style: TextStyle(color: context.muted, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          CodePanel(code: _lesson.setup['stdin'] as String),
        ],
      ],
    );
  }

  Widget _buildTrace(List<String> frames) {
    final frame = _frameIndex.clamp(0, frames.length - 1);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: context.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Rastreamento · etapa ${frame + 1} de ${frames.length}',
              style: TextStyle(
                color: context.mint,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              frames[frame],
              style: const TextStyle(fontFamily: 'monospace'),
            ),
            Row(
              children: [
                IconButton(
                  tooltip: 'Etapa anterior',
                  onPressed: frame == 0
                      ? null
                      : () => setState(() => _frameIndex--),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: LinearProgressIndicator(
                    value: (frame + 1) / frames.length,
                    color: context.mint,
                    backgroundColor: context.border,
                  ),
                ),
                IconButton(
                  tooltip: 'Próxima etapa',
                  onPressed: frame + 1 >= frames.length
                      ? null
                      : () => setState(() => _frameIndex++),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExercise() {
    final exercise = _exercise;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () {
                      _moveToTop();
                      setState(() => _previewingTheory = true);
                    },
              child: const Text('Aprender'),
            ),
            Text(
              'Praticar · ${_index + 1} de $_count',
              style: TextStyle(
                color: context.mint,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: BoxDecoration(
            color: context.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _reviewing ? 'HABILIDADES A REFORÇAR' : exercise.type.label,
                style: TextStyle(
                  color: context.mint,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  letterSpacing: .5,
                ),
              ),
              const SizedBox(height: 7),
              Semantics(
                header: true,
                child: Text(
                  exercise.prompt,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    height: 1.12,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ExerciseView(
          key: ValueKey((_position, _index)),
          exercise: exercise,
          response: _response,
          enabled: _lives > 0 && _correct == null && !_busy,
          onChanged: (response) {
            setState(() => _response = response);
            unawaited(_saveDraft());
          },
        ),
      ],
    );
  }

  Widget _buildFooter() {
    final correct = _correct;
    String label;
    VoidCallback? action;
    if (_showingTheory) {
      label =
          _currentFrames.isNotEmpty && _frameIndex + 1 < _currentFrames.length
          ? 'Próxima etapa'
          : _reviewOnly
          ? _card == _lesson.cards.length - 1
                ? 'Voltar ao aviso'
                : 'Próximo cartão'
          : _card == _lesson.cards.length - 1
          ? _previewingTheory
                ? 'Voltar ao exercício'
                : 'Ir aos exercícios'
          : 'Próximo';
      action = _advanceTheory;
    } else if (_lives == 0) {
      label = 'Recuperar cafés';
      action = _busy ? null : _showLifeDialog;
    } else if (correct != null) {
      label = 'Continuar';
      action = _busy ? null : _advanceExercise;
    } else {
      label = 'Verificar';
      action = !_busy && _exercise.canVerify(_response) ? _verify : null;
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.background,
        border: Border(top: BorderSide(color: context.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_showingTheory && correct != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Semantics(
                  liveRegion: true,
                  child: Row(
                    children: [
                      Icon(
                        correct
                            ? Icons.emoji_events_outlined
                            : Icons.info_outline,
                        color: correct ? context.mint : context.errorColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${correct ? 'Correto!' : 'Revise a resposta.'} ${_exercise.feedback[correct ? 'correct' : 'retry']}'
                          '${correct ? '\n${widget.store.xp} XP acumulados' : ''}',
                          style: TextStyle(
                            color: correct ? context.mint : context.errorColor,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            FilledButton(onPressed: action, child: Text(label)),
          ],
        ),
      ),
    );
  }

  Widget _buildResult() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 42),
        Icon(Icons.emoji_events_outlined, size: 62, color: context.amber),
        const SizedBox(height: 16),
        Text(
          'Lição concluída!',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 10),
        TweenAnimationBuilder<int>(
          tween: IntTween(begin: 0, end: _earned!),
          duration: const Duration(milliseconds: 850),
          curve: Curves.easeOutCubic,
          builder: (context, xp, _) => Text(
            _earned! > 0
                ? '+$xp XP · Cartão de Bolso liberado'
                : 'Revisão concluída',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.mint, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${widget.store.xp} XP acumulados',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Voltar à trilha'),
        ),
      ],
    );
  }
}
