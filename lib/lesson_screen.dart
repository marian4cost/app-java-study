import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'exercise_view.dart';
import 'learning_progress.dart';
import 'lesson_content.dart';
import 'theme.dart';

class LessonScreen extends StatefulWidget {
  const LessonScreen({
    super.key,
    required this.content,
    required this.preferences,
  });

  final LessonContent content;
  final SharedPreferences preferences;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  final _scroll = ScrollController();
  final _missed = <int>[];
  final _charged = <int>{};
  bool _practicing = false;
  bool _busy = false;
  int _card = 0;
  int _position = 0;
  int? _earned;
  Object? _response;
  bool? _correct;
  late final _progress = LearningProgress(widget.preferences);

  LessonContent get _lesson => widget.content;
  int get _count => _lesson.exercises.length;
  bool get _reviewing => _position == _count;
  int get _index => _reviewing ? _missed.first : _position;
  Exercise get _exercise => _lesson.exercises[_index];

  @override
  void initState() {
    super.initState();
    final stored = widget.preferences.getString(_lesson.draftKey);
    if (stored == null) return;
    final draft = jsonDecode(stored) as Json;
    _card = draft['card'] as int;
    _position = draft['position'] as int;
    _practicing = draft['practicing'] as bool;
    _missed.addAll((draft['missed'] as List).cast<int>());
    _charged.addAll((draft['charged'] as List).cast<int>());
    _response = draft['response'];
    _correct = draft['correct'] as bool?;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<bool> _saveDraft() => widget.preferences.setString(
    _lesson.draftKey,
    jsonEncode({
      'card': _card,
      'position': _position,
      'practicing': _practicing,
      'missed': _missed,
      'charged': _charged.toList(),
      'response': _response,
      'correct': _correct,
    }),
  );

  void _moveToTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _advanceTheory({bool skip = false}) {
    _moveToTop();
    setState(() {
      if (skip || _card + 1 == _lesson.cards.length) {
        _practicing = true;
      } else {
        _card++;
      }
    });
    unawaited(_saveDraft());
  }

  Future<void> _verify() async {
    final correct = _exercise.isCorrect(_response);
    setState(() => _busy = true);
    if (!correct && !_reviewing && !_charged.contains(_index)) {
      final saved = await _progress.useCoffee();
      if (!mounted) return;
      if (saved) _charged.add(_index);
    }
    if (!mounted) return;
    setState(() {
      _correct = correct;
      _busy = false;
    });
    await _saveDraft();
  }

  Future<void> _advanceExercise() async {
    final missed = [..._missed];
    var position = _position;
    if (_reviewing) {
      if (_correct == true) {
        missed.removeAt(0);
      } else {
        missed.add(missed.removeAt(0));
      }
    } else {
      if (_correct == false) missed.add(position);
      position++;
    }

    if (position == _count && missed.isEmpty) {
      setState(() => _busy = true);
      final xp = await _progress.complete(_lesson.xp);
      if (!mounted) return;
      if (xp == null) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível salvar sua conclusão. Tente novamente.',
            ),
          ),
        );
        return;
      }
      await widget.preferences.remove(_lesson.draftKey);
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
            if (!_practicing)
              TextButton(
                onPressed: () => _advanceTheory(skip: true),
                child: const Text('Praticar', style: TextStyle(color: amber)),
              ),
            Padding(
              padding: const EdgeInsets.only(right: 16, left: 5),
              child: Semantics(
                label: 'Cafés: ${_progress.coffees}',
                excludeSemantics: true,
                child: Row(
                  children: [
                    const Icon(Icons.coffee_outlined, color: amber, size: 19),
                    const SizedBox(width: 4),
                    Text(
                      '${_progress.coffees}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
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
                              _practicing ? _buildExercise() : _buildTheory(),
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
    final value = _practicing ? (_position - _missed.length) / _count : 0.0;
    final label = !_practicing
        ? 'Teoria ${_card + 1} de ${_lesson.cards.length}'
        : _reviewing
        ? 'Reforço · ${_missed.length} restante${_missed.length == 1 ? '' : 's'}'
        : 'Exercício ${_index + 1} de $_count';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: muted,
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
                Container(height: 8, color: border),
                Container(
                  height: 8,
                  width: (box.maxWidth * value)
                      .clamp(8, box.maxWidth)
                      .toDouble(),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: [Color(0xFF278DFF), mint]),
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
        Text(
          _lesson.title,
          style: const TextStyle(color: mint, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          card['title'] as String,
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 10),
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
                      ? const TextStyle(
                          color: amber,
                          fontWeight: FontWeight.w800,
                        )
                      : null,
                ),
            ],
          ),
          style: const TextStyle(fontSize: 17, height: 1.35),
        ),
        const SizedBox(height: 15),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Java',
                style: TextStyle(color: muted, fontWeight: FontWeight.w800),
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
        const Text(
          'Saída esperada',
          style: TextStyle(color: muted, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              (card['stdout'] as String).trimRight(),
              style: const TextStyle(fontFamily: 'monospace', color: mint),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExercise() {
    final exercise = _exercise;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _reviewing ? 'Habilidades a reforçar' : exercise.type.label,
          style: const TextStyle(color: mint, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          exercise.prompt,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            height: 1.18,
          ),
        ),
        const SizedBox(height: 14),
        ExerciseView(
          key: ValueKey((_position, _index)),
          exercise: exercise,
          response: _response,
          enabled: _correct == null && !_busy,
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
    if (!_practicing) {
      label = _card == _lesson.cards.length - 1
          ? 'Ir aos exercícios'
          : 'Próximo';
      action = _advanceTheory;
    } else if (correct != null) {
      label = 'Continuar';
      action = _busy ? null : _advanceExercise;
    } else {
      label = 'Verificar';
      action = !_busy && _exercise.canVerify(_response) ? _verify : null;
    }

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: background,
        border: Border(top: BorderSide(color: border)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (correct != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Semantics(
                  liveRegion: true,
                  child: Row(
                    children: [
                      Icon(
                        correct
                            ? Icons.check_circle_outline
                            : Icons.info_outline,
                        color: correct ? mint : errorColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${correct ? 'Correto!' : 'Revise a resposta.'} ${_exercise.feedback[correct ? 'correct' : 'retry']}',
                          style: TextStyle(
                            color: correct ? mint : errorColor,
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
        const Icon(Icons.emoji_events_outlined, size: 62, color: amber),
        const SizedBox(height: 16),
        Text(
          'Lição concluída!',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 10),
        Text(
          _earned! > 0
              ? '+$_earned XP · Cartão de Bolso liberado'
              : 'Revisão concluída',
          textAlign: TextAlign.center,
          style: const TextStyle(color: mint, fontWeight: FontWeight.w800),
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
