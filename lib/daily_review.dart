import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'course_store.dart';
import 'exercise_view.dart';
import 'theme.dart';

class DailyReviewScreen extends StatefulWidget {
  const DailyReviewScreen({super.key, required this.store});

  final CourseStore store;

  @override
  State<DailyReviewScreen> createState() => _DailyReviewScreenState();
}

class _DailyReviewScreenState extends State<DailyReviewScreen> {
  late final List<ReviewItem> _items = List.unmodifiable(
    widget.store.dailyReview,
  );
  int _index = 0;
  Object? _response;
  bool? _correct;
  bool _busy = false;
  int? _earned;

  ReviewItem get _current => _items[_index];

  Future<void> _verify() async {
    if (_busy || _correct != null) return;
    final item = _current;
    final correct = item.exercise.isCorrect(_response);
    unawaited(
      correct ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact(),
    );
    setState(() => _busy = true);
    await widget.store.recordReviewAttempt(
      item.lesson,
      item.exercise,
      correct: correct,
    );
    if (!mounted) return;
    setState(() {
      _correct = correct;
      _busy = false;
    });
  }

  Future<void> _continue() async {
    if (_busy || _correct != true) return;
    if (_index + 1 < _items.length) {
      setState(() {
        _index++;
        _response = null;
        _correct = null;
      });
      return;
    }
    setState(() => _busy = true);
    final earned = await widget.store.completeDailyReview(_items);
    if (!mounted) return;
    setState(() {
      _earned = earned;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_earned == null ? 'Revisão diária' : 'Revisão concluída'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: _items.isEmpty
                ? _buildEmpty()
                : _earned != null
                ? _buildResult()
                : _buildExercise(),
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle_outline, color: context.mint, size: 48),
          const SizedBox(height: 14),
          Text(
            'Tudo em dia',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            'As questões que você errou voltam aqui quando chegar a hora de revisar.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted),
          ),
        ],
      ),
    );
  }

  Widget _buildExercise() {
    final item = _current;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Questão ${_index + 1} de ${_items.length}',
                style: TextStyle(
                  color: context.mint,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (_index + (_correct == true ? 1 : 0)) / _items.length,
                  color: context.mint,
                  backgroundColor: context.border,
                  minHeight: 7,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                item.lesson.title,
                style: TextStyle(color: context.muted, fontSize: 13),
              ),
              const SizedBox(height: 5),
              Text(
                item.exercise.prompt,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ExerciseView(
              key: ValueKey('${item.lesson.id}/${item.exercise.data['id']}'),
              exercise: item.exercise,
              response: _response,
              enabled: (_correct == null || _correct == false) && !_busy,
              onChanged: (value) => setState(() {
                _response = value;
                _correct = null;
              }),
            ),
          ),
        ),
        _buildFooter(item),
      ],
    );
  }

  Widget _buildFooter(ReviewItem item) {
    final correct = _correct;
    final label = correct == true
        ? _index + 1 == _items.length
              ? 'Concluir revisão'
              : 'Próxima questão'
        : 'Verificar';
    final canVerify =
        correct == null && item.exercise.canVerify(_response) && !_busy;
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
                        color: correct ? context.mint : context.errorColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${correct ? 'Correto!' : 'Tente novamente.'} ${item.exercise.feedback[correct ? 'correct' : 'retry']}',
                          style: TextStyle(
                            color: correct ? context.mint : context.errorColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            FilledButton(
              onPressed: _busy
                  ? null
                  : correct == true
                  ? _continue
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

  Widget _buildResult() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.emoji_events_rounded, color: context.amber, size: 56),
          const SizedBox(height: 14),
          Text(
            'Revisão concluída!',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 10),
          TweenAnimationBuilder<int>(
            tween: IntTween(begin: 0, end: _earned!),
            duration: const Duration(milliseconds: 750),
            curve: Curves.easeOutCubic,
            builder: (context, xp, _) => Text(
              _earned! > 0
                  ? '+$xp XP · cafés recuperados'
                  : 'XP diário já resgatado',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.mint,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text('${widget.store.xp} XP acumulados', textAlign: TextAlign.center),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Voltar'),
          ),
        ],
      ),
    );
  }
}
