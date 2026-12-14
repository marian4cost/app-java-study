import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'course_store.dart';
import 'daily_review.dart';
import 'exercise_view.dart';
import 'lesson_content.dart';
import 'lesson_screen.dart';
import 'playground.dart';
import 'progress_backup_panel.dart';
import 'theme.dart';

const _worldTitles = {
  'fundamentos': 'Fundamentos e Lógica Pura',
  'controle': 'Controle de Fluxo',
  'poo': 'Modularização e POO',
  'estaticas': 'Estruturas Lineares Estáticas',
  'ed1': 'Estruturas de Dados 1',
};
const _goals = [10, 15, 25];

class Trail extends StatefulWidget {
  const Trail({super.key, required this.store});
  final CourseStore store;

  @override
  State<Trail> createState() => _TrailState();
}

class _TrailState extends State<Trail> {
  CourseStore get _store => widget.store;
  final _worldOrder = _worldTitles.keys.toList();
  late String _world = _nextLesson?.worldId ?? _store.lessons.last.worldId;
  int _tab = 0;
  bool _unlockedCardsOnly = false;
  PlaygroundSample? _playgroundSample;
  int _restoredProgress = 0;
  bool _openingReview = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        unawaited(_refreshDailyReview());
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _refreshDailyReview() async {
    await _store.refreshDailyReview();
    if (mounted) setState(() {});
  }

  Future<void> _openDailyReview() async {
    if (_openingReview) return;
    _openingReview = true;
    try {
      await _refreshDailyReview();
      if (!mounted || _store.dailyReviewClaimed || _store.dailyReview.isEmpty) {
        return;
      }
      await Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => DailyReviewScreen(store: _store)),
      );
      if (mounted) setState(() {});
    } finally {
      _openingReview = false;
    }
  }

  LessonContent? get _nextLesson => _store.lessons
      .where((lesson) => !_store.isComplete(lesson.id))
      .firstOrNull;

  Iterable<LessonContent> _phases(String world) =>
      _store.lessons.where((lesson) => lesson.worldId == world);

  int _worldNumber(String world) => _worldOrder.indexOf(world) + 1;

  Future<void> _showTopic(LessonContent lesson, int phase) async {
    final unlocked = _store.isUnlocked(lesson.id);
    final completed = _store.isComplete(lesson.id);
    final previous = _store.lessons.indexOf(lesson) - 1;
    final title = lesson.title;
    final resume = _store.draft(lesson) != null;
    final start = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      backgroundColor: surface,
      isScrollControlled: true,
      builder: (sheet) => SingleChildScrollView(
        child: _SheetBody(
          title: title,
          subtitle:
              'FASE ${_worldNumber(lesson.worldId)}.$phase · ${lesson.minutes} min',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(lesson.objective),
              const SizedBox(height: 14),
              if (unlocked)
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: amber),
                  onPressed: () => Navigator.pop(sheet, true),
                  child: Text(
                    resume
                        ? 'Retomar lição'
                        : completed
                        ? 'Revisar lição'
                        : 'Começar +${lesson.xp} XP',
                  ),
                )
              else
                Text(
                  'Antes, conclua ${_store.lessons[previous].title}.',
                  style: const TextStyle(color: muted),
                ),
            ],
          ),
        ),
      ),
    );
    if (start != true || !mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => LessonScreen(
          content: _store.lessonForAttempt(lesson),
          store: _store,
        ),
      ),
    );
    if (!mounted) return;
    final justCompleted = !completed && _store.isComplete(lesson.id);
    final next = _nextLesson;
    final finishedWorld =
        justCompleted &&
        _phases(lesson.worldId).every((phase) => _store.isComplete(phase.id));
    setState(() {
      if (justCompleted && next != null) {
        _world = next.worldId;
      }
    });
    if (finishedWorld) await _celebrateWorld(lesson.worldId);
  }

  Future<void> _celebrateWorld(String world) async {
    unawaited(HapticFeedback.mediumImpact());
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 480);
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        icon: TweenAnimationBuilder<double>(
          tween: Tween(begin: .55, end: 1),
          duration: duration,
          curve: Curves.easeOutBack,
          builder: (_, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: const Icon(Icons.emoji_events_rounded, size: 56, color: amber),
        ),
        title: Text('Mundo ${_worldNumber(world)} concluído!'),
        content: Text(
          _nextLesson == null
              ? 'Você concluiu a trilha de Java e Estruturas de Dados 1.'
              : 'Você concluiu ${_worldTitles[world]}. O próximo mundo está disponível.',
          textAlign: TextAlign.center,
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Continuar na trilha'),
          ),
        ],
      ),
    );
  }

  Future<void> _showCard(LessonContent lesson) async {
    final card = lesson.pocketCard;
    final theory = lesson.cards.first;
    final code = card['code'] as String? ?? theory['code'] as String;
    final stdout =
        card['stdout'] as String? ?? theory['stdout'] as String? ?? '';
    final source = lesson.source;
    final pages = (source['pages'] as List).join('–');
    final useExample = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      backgroundColor: surface,
      isScrollControlled: true,
      builder: (sheet) => SingleChildScrollView(
        child: _SheetBody(
          title: card['title'] as String,
          subtitle: 'Cartão de Bolso · ${lesson.title}',
          child: _store.isComplete(lesson.id)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in (card['bullets'] as List).cast<String>())
                      Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: Text('• $line'),
                      ),
                    Text(
                      '${source['title']} · seção ${source['section']}'
                      '${pages.isEmpty ? '' : ' · pp. $pages'}',
                      style: const TextStyle(color: muted),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Exemplo Java',
                            style: TextStyle(
                              color: muted,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Copiar programa Java',
                          icon: const Icon(Icons.copy_outlined, size: 20),
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: lesson.program(code)),
                            );
                            if (sheet.mounted) {
                              ScaffoldMessenger.of(sheet).showSnackBar(
                                const SnackBar(
                                  content: Text('Programa Java copiado.'),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                    CodePanel(code: code),
                    if (lesson.setup['stdin'] is String) ...[
                      const SizedBox(height: 10),
                      const Text(
                        'Entrada do programa',
                        style: TextStyle(
                          color: muted,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      CodePanel(code: lesson.setup['stdin'] as String),
                    ],
                    if (stdout.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      const Text(
                        'Saída esperada',
                        style: TextStyle(
                          color: muted,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: SelectableText(
                          stdout.trimRight(),
                          style: const TextStyle(
                            color: mint,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: () => Navigator.pop(sheet, true),
                      icon: const Icon(Icons.terminal_rounded),
                      label: const Text('Testar no Playground'),
                    ),
                    for (final item
                        in (card['recursos_extras'] as List? ?? [])
                            .cast<Json>())
                      TextButton.icon(
                        onPressed: () async {
                          final opened = await launchUrl(
                            Uri.parse(item['url'] as String),
                            mode: LaunchMode.externalApplication,
                          );
                          if (!opened && sheet.mounted) {
                            ScaffoldMessenger.of(sheet).showSnackBar(
                              const SnackBar(
                                content: Text('Não foi possível abrir o link.'),
                              ),
                            );
                          }
                        },
                        icon: Icon(
                          item['type'] == 'video'
                              ? Icons.play_circle_outline
                              : Icons.open_in_new_rounded,
                        ),
                        label: Text(item['title'] as String),
                      ),
                  ],
                )
              : const Text('Conclua a fase para desbloquear o resumo offline.'),
        ),
      ),
    );
    if (useExample == true && mounted) {
      setState(() {
        _playgroundSample = PlaygroundSample(
          lesson.program(code),
          stdin: lesson.setup['stdin'] as String? ?? '',
        );
        _tab = 2;
      });
    }
  }

  Widget _dailyReviewTile() {
    final count = _store.dailyReview.length;
    final claimed = _store.dailyReviewClaimed;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
      child: Card(
        margin: EdgeInsets.zero,
        color: surface,
        child: ListTile(
          leading: Icon(
            claimed ? Icons.check_circle_outline : Icons.replay_circle_filled,
            color: mint,
          ),
          title: Text(
            claimed ? 'Revisão diária concluída' : 'Revisão Diária +15 XP',
          ),
          subtitle: Text(
            claimed
                ? 'Volte amanhã para uma nova revisão.'
                : count == 0
                ? 'Pratique uma lição para liberar a revisão.'
                : '$count ${count == 1 ? 'questão' : 'questões'} para reforçar e recuperar vidas.',
          ),
          trailing: claimed || count == 0
              ? null
              : const Icon(Icons.chevron_right),
          onTap: _openDailyReview,
        ),
      ),
    );
  }

  LessonContent get _featured {
    final phases = _phases(_world);
    return phases.where((item) => !_store.isComplete(item.id)).firstOrNull ??
        phases.last;
  }

  @override
  Widget build(BuildContext context) {
    const labels = ['Trilha', 'Cartões', 'Playground', 'Perfil'];
    const titles = ['Java', 'Cartões de Bolso', 'Playground Java', 'Perfil'];
    const icons = [
      Icons.code_rounded,
      Icons.lightbulb_outline_rounded,
      Icons.terminal_rounded,
      Icons.person_outline_rounded,
    ];
    final typingInEditor =
        _tab == 2 && MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          titles[_tab],
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          if (_tab == 0) ...[
            _Metric(
              icon: Icons.local_fire_department_outlined,
              label: 'Ofensiva',
              value: _store.streak,
            ),
            const SizedBox(width: 10),
            IconButton(
              tooltip: 'Cartão de Bolso da fase',
              onPressed: () => _showCard(_featured),
              icon: const Icon(Icons.menu_book_outlined, color: mint),
            ),
            const SizedBox(width: 5),
          ],
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          _buildMap(),
          _buildIndex(),
          Playground(
            key: ValueKey(_restoredProgress),
            store: _store,
            sample: _playgroundSample,
          ),
          _buildProfile(),
        ],
      ),
      bottomNavigationBar: typingInEditor
          ? null
          : NavigationBar(
              height: 68,
              backgroundColor: surface,
              indicatorColor: const Color(0xFF185344),
              selectedIndex: _tab,
              onDestinationSelected: (index) => setState(() => _tab = index),
              destinations: [
                for (var i = 0; i < labels.length; i++)
                  NavigationDestination(icon: Icon(icons[i]), label: labels[i]),
              ],
            ),
    );
  }

  Widget _buildMap() {
    final world = _worldNumber(_world);
    final title = _worldTitles[_world]!;
    final phases = _phases(_world).toList(growable: false);
    final completed = phases.where((item) => _store.isComplete(item.id)).length;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 570),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (i, id) in _worldOrder.indexed)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text('Mundo ${i + 1}'),
                          showCheckmark: false,
                          selected: _world == id,
                          onSelected: _phases(id).isEmpty
                              ? null
                              : (_) => setState(() => _world = id),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: amber,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'MUNDO $world · $completed/${phases.length} FASES',
                              style: const TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                                letterSpacing: .7,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              title,
                              style: const TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w900,
                                fontSize: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Abrir resumo da fase',
                        onPressed: () => _showCard(_featured),
                        icon: const Icon(Icons.menu_book_outlined, color: ink),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                key: PageStorageKey('trail.$_world'),
                padding: const EdgeInsets.only(top: 9, bottom: 12),
                child: Column(
                  children: [
                    _dailyReviewTile(),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        final scale =
                            MediaQuery.textScalerOf(context).scale(14) / 14;
                        final nodeSpacing =
                            146.0 + (scale - 1).clamp(0, 2) * 46;
                        const offsets = [0.0, .21, -.21, 0.0];
                        final points = [
                          for (var i = 0; i < phases.length; i++)
                            Offset(
                              width * (.5 + offsets[i % offsets.length]),
                              i * nodeSpacing + 38,
                            ),
                        ];
                        final nodeWidth = (width * .46)
                            .clamp(104, 210)
                            .toDouble();
                        return SizedBox(
                          width: width,
                          height: nodeSpacing * phases.length,
                          child: CustomPaint(
                            painter: _TrailLinks(points),
                            child: Stack(
                              children: [
                                for (final (i, lesson) in phases.indexed)
                                  Positioned(
                                    width: nodeWidth,
                                    left: points[i].dx - nodeWidth / 2,
                                    top: points[i].dy - 38,
                                    child: _TrailNode(
                                      title: lesson.title,
                                      icon: const [
                                        Icons.terminal_rounded,
                                        Icons.route_outlined,
                                        Icons.view_in_ar_outlined,
                                        Icons.grid_view_rounded,
                                        Icons.layers_outlined,
                                      ][world - 1],
                                      locked: !_store.isUnlocked(lesson.id),
                                      complete: _store.isComplete(lesson.id),
                                      onPressed: () =>
                                          _showTopic(lesson, i + 1),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIndex() {
    final availableWorlds = _worldOrder.where((world) {
      final phases = _phases(world);
      return phases.isNotEmpty &&
          (!_unlockedCardsOnly ||
              phases.any((lesson) => _store.isComplete(lesson.id)));
    }).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Todos')),
              ButtonSegment(value: true, label: Text('Desbloqueados')),
            ],
            selected: {_unlockedCardsOnly},
            onSelectionChanged: (selected) =>
                setState(() => _unlockedCardsOnly = selected.single),
          ),
        ),
        Expanded(
          child: availableWorlds.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.menu_book_outlined,
                          color: mint,
                          size: 38,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _unlockedCardsOnly
                              ? 'Nenhum Cartão de Bolso desbloqueado ainda.'
                              : 'Nenhum módulo disponível.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: muted),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 22),
                  children: [
                    for (final world in availableWorlds) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 14, 8, 5),
                        child: Text(
                          _worldTitles[world]!,
                          style: const TextStyle(
                            color: mint,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      for (final lesson in _phases(world))
                        if (!_unlockedCardsOnly || _store.isComplete(lesson.id))
                          Card(
                            color: surface,
                            child: ListTile(
                              leading: Icon(
                                _store.isComplete(lesson.id)
                                    ? Icons.menu_book_outlined
                                    : Icons.lock_outline,
                              ),
                              title: Text(lesson.pocketCard['title'] as String),
                              subtitle: Text(
                                _store.isComplete(lesson.id)
                                    ? lesson.title
                                    : 'Desbloqueie ao concluir a fase',
                              ),
                              onTap: () => _showCard(lesson),
                            ),
                          ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildProfile() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      const CircleAvatar(
        radius: 36,
        backgroundColor: surface,
        foregroundColor: mint,
        child: Icon(Icons.person_outline_rounded, size: 36),
      ),
      const SizedBox(height: 9),
      Text(
        'Estudante de Java',
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 16),
      _profileRow(Icons.bolt_rounded, 'XP total', '${_store.xp} XP'),
      _profileRow(
        Icons.local_fire_department_outlined,
        'Ofensiva diária',
        '${_store.streak} dia${_store.streak == 1 ? '' : 's'}',
      ),
      _profileRow(
        Icons.flag_outlined,
        'Fases concluídas',
        '${_store.completedPhases}',
      ),
      const SizedBox(height: 14),
      DropdownButtonFormField<int>(
        key: ValueKey(('daily-goal', _restoredProgress)),
        initialValue: _store.dailyGoal,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Meta diária',
          border: OutlineInputBorder(),
        ),
        items: [
          for (final minutes in _goals)
            DropdownMenuItem(
              value: minutes,
              child: Text('$minutes minutos por dia'),
            ),
        ],
        onChanged: (minutes) async {
          if (minutes == null || minutes == _store.dailyGoal) return;
          await _store.setDailyGoal(minutes);
          if (mounted) setState(() {});
        },
      ),
      const SizedBox(height: 16),
      ProgressBackupPanel(
        store: _store,
        onRestored: () => setState(() {
          _restoredProgress++;
          _playgroundSample = null;
          _world = _nextLesson?.worldId ?? _store.lessons.last.worldId;
        }),
      ),
      if (kDebugMode) ...[
        const SizedBox(height: 28),
        OutlinedButton.icon(
          icon: const Icon(Icons.restart_alt_rounded),
          label: const Text('Resetar progresso de teste'),
          onPressed: _confirmProgressReset,
        ),
      ],
    ],
  );

  Future<void> _confirmProgressReset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: amber),
        title: const Text('Resetar progresso de teste?'),
        content: const Text(
          'Esta ação apagará XP, ofensiva, fases concluídas e tentativas salvas neste dispositivo. '
          'Meta diária, onboarding e código do Playground serão preservados.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: amber),
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Resetar progresso'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _store.resetProgress();
      if (!mounted) return;
      setState(() {
        _world = _worldOrder.first;
        _tab = 0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Progresso de teste resetado.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível resetar o progresso.')),
      );
    }
  }

  Widget _profileRow(IconData icon, String name, String value) => Card(
    color: surface,
    child: ListTile(
      leading: Icon(icon, color: amber),
      title: Text(name),
      trailing: Text(
        value,
        style: const TextStyle(fontWeight: FontWeight.w900),
      ),
    ),
  );
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Row(
        children: [
          Icon(icon, color: amber, size: 20),
          const SizedBox(width: 4),
          Text('$value', style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _SheetBody extends StatelessWidget {
  const _SheetBody({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: muted)),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

class _TrailNode extends StatelessWidget {
  const _TrailNode({
    required this.title,
    required this.icon,
    required this.locked,
    required this.complete,
    required this.onPressed,
  });

  final String title;
  final IconData icon;
  final bool locked;
  final bool complete;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final accent = locked ? border : mint;
    return Semantics(
      button: true,
      label:
          '$title, ${complete
              ? 'concluída'
              : locked
              ? 'bloqueada'
              : 'disponível'}',
      excludeSemantics: true,
      onTap: onPressed,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          children: [
            SizedBox(
              width: 76,
              height: 76,
              child: CustomPaint(
                painter: _Hexagon(outline: accent, complete: complete),
                child: Center(
                  child: Icon(
                    complete ? Icons.check_rounded : icon,
                    color: complete
                        ? ink
                        : locked
                        ? muted
                        : mint,
                    size: 29,
                  ),
                ),
              ),
            ),
            Container(
              color: background,
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (locked) ...[
                  const Icon(
                    Icons.lock_outline_rounded,
                    color: amber,
                    size: 12,
                  ),
                  const SizedBox(width: 5),
                ],
                SizedBox(
                  width: 48,
                  child: LinearProgressIndicator(
                    value: complete ? 1 : 0,
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(8),
                    backgroundColor: border,
                    color: mint,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Hexagon extends CustomPainter {
  const _Hexagon({required this.outline, required this.complete});
  final Color outline;
  final bool complete;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * .5, 3)
      ..lineTo(w - 5, h * .27)
      ..lineTo(w - 5, h * .71)
      ..lineTo(w * .5, h - 5)
      ..lineTo(5, h * .71)
      ..lineTo(5, h * .27)
      ..close();
    canvas.drawPath(
      path.shift(const Offset(0, 4)),
      Paint()..color = outline.withValues(alpha: .28),
    );
    canvas.drawPath(path, Paint()..color = complete ? mint : surface);
    canvas.drawPath(
      path,
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_Hexagon old) =>
      outline != old.outline || complete != old.complete;
}

class _TrailLinks extends CustomPainter {
  const _TrailLinks(this.points);
  final List<Offset> points;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = border
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i < points.length; i++) {
      final from = points[i - 1];
      final to = points[i];
      for (var segment = 0; segment < 18; segment += 2) {
        canvas.drawLine(
          Offset.lerp(from, to, segment / 18)!,
          Offset.lerp(from, to, (segment + 1) / 18)!,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_TrailLinks old) => !identical(points, old.points);
}
