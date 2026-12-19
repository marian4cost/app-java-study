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
import 'placement_screen.dart';
import 'progress_backup_panel.dart';
import 'study_block.dart';
import 'theme.dart';
import 'world_project.dart';
import 'world_project_screen.dart';

const _worldTitles = {
  'fundamentos': 'Fundamentos de programação',
  'controle': 'Controle de fluxo',
  'poo': 'Programação orientada a objetos',
  'estaticas': 'Estruturas lineares estáticas',
  'ed1': 'Estruturas de Dados 1',
};
const _worldIcons = [
  Icons.terminal_rounded,
  Icons.route_outlined,
  Icons.view_in_ar_outlined,
  Icons.grid_view_rounded,
  Icons.layers_outlined,
];
const _goals = [10, 15, 25];

class Trail extends StatefulWidget {
  const Trail({super.key, required this.store});
  final CourseStore store;

  @override
  State<Trail> createState() => _TrailState();
}

class _TrailState extends State<Trail> {
  List<Color> get _worldColors => [
    context.mint,
    context.isDark ? const Color(0xFFFFAE96) : const Color(0xFFA53C2C),
    context.successInk,
    context.isDark ? const Color(0xFFAAC7FF) : const Color(0xFF3B5786),
    context.isDark ? const Color(0xFFE9BA91) : const Color(0xFF6F4833),
  ];
  List<Color> get _worldSurfaces => [
    context.accentSurface,
    context.isDark ? const Color(0xFF472820) : const Color(0xFFF1D9CB),
    context.successSurface,
    context.isDark ? const Color(0xFF23374E) : const Color(0xFFD9E7F3),
    context.isDark ? const Color(0xFF453124) : const Color(0xFFECDFC9),
  ];

  CourseStore get _store => widget.store;
  final _worldOrder = _worldTitles.keys.toList();
  final _trailScroll = ScrollController();
  final _worldMarkers = {for (final id in _worldTitles.keys) id: GlobalKey()};
  final _phaseMarkers = <String, GlobalKey>{};
  bool _openingLesson = false;
  int _tab = 0;
  bool _unlockedCardsOnly = false;
  bool _showAchievements = false;
  PlaygroundSample? _playgroundSample;
  int _restoredProgress = 0;
  bool _openingReview = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _featured.worldId != _store.lessons.first.worldId) {
        unawaited(_goToWorld(_featured.worldId));
      }
    });
    _lifecycle = AppLifecycleListener(
      onResume: () {
        unawaited(_refreshDailyReview());
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _trailScroll.dispose();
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

  LessonContent? get _nextLesson {
    final pending = _store.lessons.where(
      (lesson) =>
          !_store.isComplete(lesson.id) &&
          !_store.isPlacementWaived(lesson.id) &&
          _store.isUnlocked(lesson.id),
    );
    return pending
            .where((lesson) => _store.draft(lesson) != null)
            .firstOrNull ??
        pending.firstOrNull;
  }

  Iterable<LessonContent> _phases(String world) =>
      _store.lessons.where((lesson) => lesson.worldId == world);

  int _worldNumber(String world) => _worldOrder.indexOf(world) + 1;

  Future<void> _showTopic(LessonContent lesson, int phase) async {
    final unlocked = _store.isUnlocked(lesson.id);
    final completed = _store.isComplete(lesson.id);
    final prerequisite = unlocked ? null : _nextLesson;
    final title = lesson.title;
    final resume = _store.draft(lesson) != null;
    final blocks = StudyBlock.forLesson(lesson);
    final destination = await showModalBottomSheet<LessonContent>(
      context: context,
      showDragHandle: true,
      backgroundColor: context.surface,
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
              if (blocks.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  '${blocks.length} miniatividades',
                  style: Theme.of(sheet).textTheme.titleSmall,
                ),
                for (final (i, block) in blocks.indexed)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${i + 1}. ${block.title} · ${block.exercises} ${block.exercises == 1 ? 'exercício' : 'exercícios'}',
                      style: TextStyle(color: sheet.muted),
                    ),
                  ),
              ],
              const SizedBox(height: 14),
              if (unlocked)
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: context.amber,
                    foregroundColor: Theme.of(context).colorScheme.onSecondary,
                  ),
                  onPressed: () => Navigator.pop(sheet, lesson),
                  child: Text(
                    resume
                        ? 'Retomar lição'
                        : completed
                        ? 'Revisar lição'
                        : 'Começar lição',
                  ),
                )
              else if (prerequisite != null) ...[
                Text(
                  'Antes, conclua ${prerequisite.title}.',
                  style: TextStyle(color: context.muted),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.pop(sheet, prerequisite),
                  child: const Text('Ir à fase pendente'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (!mounted || destination == null) return;
    if (destination.id == lesson.id) {
      await _openLesson(lesson);
    } else {
      final target = _phaseMarkers[destination.id]?.currentContext;
      if (target != null && target.mounted) {
        await Scrollable.ensureVisible(target, duration: _scrollDuration);
      }
    }
  }

  Future<void> _openLesson(LessonContent lesson) async {
    if (_openingLesson || !_store.isUnlocked(lesson.id)) return;
    _openingLesson = true;
    final completed = _store.isComplete(lesson.id);
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => LessonScreen(
            content: _store.lessonForAttempt(lesson),
            store: _store,
          ),
        ),
      );
      if (!mounted) return;
      setState(() {});
      if (completed || !_store.isComplete(lesson.id)) return;
      if (_phases(
        lesson.worldId,
      ).every((phase) => _store.isComplete(phase.id))) {
        await _celebrateWorld(lesson.worldId);
      }
      if (!mounted) return;
      final next = _nextLesson;
      if (next != null && next.worldId != lesson.worldId) {
        await _goToWorld(next.worldId);
      }
    } finally {
      _openingLesson = false;
    }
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
          child: Icon(
            Icons.emoji_events_rounded,
            size: 56,
            color: context.amber,
          ),
        ),
        title: Text('Mundo ${_worldNumber(world)} concluído!'),
        content: Text(
          '${_nextLesson == null ? 'Você concluiu a trilha de Java e Estruturas de Dados 1.' : 'Você concluiu ${_worldTitles[world]}. O próximo mundo está disponível.'}\n\n${_store.xp} XP acumulados',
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
      backgroundColor: context.surface,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SingleChildScrollView(
        child: _SheetBody(
          title: card['title'] as String,
          subtitle: _store.isComplete(lesson.id)
              ? 'Cartão de Bolso · Offline'
              : 'Cartão de Bolso · ${lesson.title}',
          child: _store.isComplete(lesson.id)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in (card['bullets'] as List).cast<String>())
                      Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: Text(
                          line,
                          style: const TextStyle(fontSize: 16, height: 1.45),
                        ),
                      ),
                    Text(
                      '${source['title']} · seção ${source['section']}'
                      '${pages.isEmpty ? '' : ' · pp. $pages'}',
                      style: TextStyle(color: context.muted),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Exemplo Java',
                            style: TextStyle(
                              color: context.muted,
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
                      Text(
                        'Entrada do programa',
                        style: TextStyle(
                          color: context.muted,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      CodePanel(code: lesson.setup['stdin'] as String),
                    ],
                    if (stdout.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Saída esperada',
                        style: TextStyle(
                          color: context.muted,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: context.successSurface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: SelectableText(
                          stdout.trimRight(),
                          style: TextStyle(
                            color: context.successInk,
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
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        margin: EdgeInsets.zero,
        color: context.surface,
        child: ListTile(
          leading: Icon(
            claimed ? Icons.check_circle_outline : Icons.replay_circle_filled,
            color: context.mint,
          ),
          title: Text(claimed ? 'Revisão diária concluída' : 'Revisão diária'),
          subtitle: Text(
            claimed
                ? 'Volte amanhã para uma nova revisão.'
                : count == 0
                ? 'Pratique uma lição para liberar a revisão.'
                : '$count ${count == 1 ? 'questão' : 'questões'} para reforçar e recuperar cafés.',
          ),
          trailing: claimed || count == 0
              ? null
              : const Icon(Icons.chevron_right),
          onTap: _openDailyReview,
        ),
      ),
    );
  }

  LessonContent get _featured => _nextLesson ?? _store.lessons.last;

  @override
  Widget build(BuildContext context) {
    const labels = ['Trilha', 'Cartões', 'Playground', 'Perfil'];
    const titles = [
      'Java em Prática',
      'Cartões de Bolso',
      'Playground Java',
      'Perfil',
    ];
    const icons = [
      Icons.route_outlined,
      Icons.menu_book_outlined,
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
              icon: Icons.local_fire_department_rounded,
              label: 'Ofensiva',
              value: '${_store.streak}',
            ),
            const SizedBox(width: 10),
            _Metric(
              icon: Icons.local_cafe_rounded,
              label: 'Cafés',
              value: '${_store.lives(_featured) ?? 5}/5',
            ),
            const SizedBox(width: 16),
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
              backgroundColor: context.surface,
              indicatorColor: context.accentSurface,
              selectedIndex: _tab,
              onDestinationSelected: (index) => setState(() => _tab = index),
              destinations: [
                for (var i = 0; i < labels.length; i++)
                  NavigationDestination(icon: Icon(icons[i]), label: labels[i]),
              ],
            ),
    );
  }

  Future<void> _openPlacement(String world, {bool proficiency = false}) async {
    final topics = proficiency
        ? {if (_store.isWorldComplete(world)) world}
        : _store
              .placementPrerequisites(world)
              .map((lesson) => lesson.worldId)
              .toSet();
    if (topics.isEmpty) return;
    final index = _worldNumber(world) - 1;
    final start = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        icon: _AssessmentEmblem(
          icon: _worldIcons[index],
          accent: _worldColors[index],
          tint: _worldSurfaces[index],
        ),
        title: Text(_worldTitles[world]!),
        content: SingleChildScrollView(
          child: ListBody(
            children: [
              const Text(
                'Conteúdo da prova',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              for (final id in topics) Text(_worldTitles[id]!),
              const SizedBox(height: 12),
              Text(
                'Você começa com 5 cafés. Cada erro custa um café. '
                '${proficiency ? 'Termine com pelo menos um café para conquistar o troféu de proficiência.' : 'Termine com pelo menos um café para liberar o Mundo.'}',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Agora não'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Começar prova'),
          ),
        ],
      ),
    );
    if (!mounted || start != true) return;
    final passed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PlacementScreen(
          store: _store,
          targetWorldId: world,
          targetWorldTitle: _worldTitles[world]!,
          proficiency: proficiency,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {});
    if (passed == true && !proficiency) await _goToWorld(world);
  }

  Duration get _scrollDuration => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 280);

  Future<void> _goToWorld(String world) async {
    final target = _worldMarkers[world]?.currentContext;
    if (target == null) return;
    await Scrollable.ensureVisible(target, duration: _scrollDuration);
  }

  String _worldProgress(String id) {
    final phases = _phases(id);
    final completed = phases.where((phase) => _store.isComplete(phase.id));
    final waived = phases.where((phase) => _store.isPlacementWaived(phase.id));
    final progress = '${completed.length} de ${phases.length} fases';
    return waived.isEmpty ? progress : '$progress · ${waived.length} por prova';
  }

  Widget _buildMap() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 570),
        child: SingleChildScrollView(
          key: const PageStorageKey('trail.vertical'),
          controller: _trailScroll,
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final world in _worldOrder)
                if (_phases(world).isNotEmpty) ...[
                  _buildWorldSection(world),
                  if (world == _featured.worldId) _dailyReviewTile(),
                ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWorldSection(String world) {
    final number = _worldNumber(world);
    final icon = _worldIcons[number - 1];
    final accent = _worldColors[number - 1];
    final tint = _worldSurfaces[number - 1];
    final lessons = _phases(world).toList(growable: false);
    final current = world == _featured.worldId;
    final available = _store.isUnlocked(lessons.first.id);
    final marker = !available
        ? 'A seguir · Mundo $number'
        : current && number > 1
        ? 'Novo Mundo · Mundo $number'
        : 'Mundo $number';
    final foreground = current ? context.onAccent : context.ink;
    return Padding(
      key: _worldMarkers[world],
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: current ? accent : tint,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 23,
                      backgroundColor: current ? context.onAccent : accent,
                      foregroundColor: current ? accent : context.onAccent,
                      child: Icon(icon),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            marker,
                            style: TextStyle(color: foreground, fontSize: 12),
                          ),
                          Text(
                            _worldTitles[world]!,
                            style: TextStyle(
                              color: foreground,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            _worldProgress(world),
                            style: TextStyle(color: foreground, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          if (_store.isPlacementAvailable(world) ||
              _store.placedWorlds.contains(world))
            _assessmentNode(world, proficiency: false),
          for (final (i, lesson) in lessons.indexed) ...[
            if (i != 0)
              ExcludeSemantics(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 39),
                    child: Transform.rotate(
                      angle: i.isOdd ? -.63 : .63,
                      child: Container(
                        height: 16,
                        width: 2,
                        color: context.border,
                      ),
                    ),
                  ),
                ),
              ),
            Padding(
              key: _phaseMarkers.putIfAbsent(lesson.id, GlobalKey.new),
              padding: EdgeInsets.only(left: i.isOdd ? 24 : 0),
              child: _TrailNode(
                key: ValueKey('trail.phase.${lesson.id}'),
                title: lesson.title,
                icon: icon,
                accent: accent,
                tint: tint,
                current: lesson.id == _nextLesson?.id,
                locked: !_store.isUnlocked(lesson.id),
                complete: _store.isComplete(lesson.id),
                waived: _store.isPlacementWaived(lesson.id),
                inProgress:
                    !_store.isComplete(lesson.id) &&
                    _store.draft(lesson) != null,
                onPressed: () => _showTopic(lesson, i + 1),
              ),
            ),
            if (lesson.id == _nextLesson?.id)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 56),
                  child: FilledButton(
                    key: const ValueKey('trail.continue'),
                    onPressed: () => _openLesson(lesson),
                    style: FilledButton.styleFrom(backgroundColor: accent),
                    child: Text(
                      '${_store.draft(lesson) == null ? 'Começar lição' : 'Continuar lição'} · ${lesson.minutes} min',
                    ),
                  ),
                ),
              ),
          ],
          if (_store.isWorldComplete(world) ||
              _store.proficientWorlds.contains(world))
            _assessmentNode(world, proficiency: true),
          if (worldProjects[world] case final project?)
            _projectNode(world, project),
        ],
      ),
    );
  }

  Widget _projectNode(String world, WorldProject project) {
    final complete = _store.isProjectComplete(world);
    final available = _store.isWorldComplete(world) || complete;
    final hasDraft = _store.projectCode(world) != null;
    return ListTile(
      key: ValueKey('trail.project.$world'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      leading: CircleAvatar(
        backgroundColor: available ? context.accentSurface : context.surface,
        foregroundColor: available ? context.mint : context.muted,
        child: Icon(
          complete ? Icons.emoji_events_outlined : Icons.code_rounded,
        ),
      ),
      title: Text(
        project.title,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Text(
        complete
            ? 'Miniprojeto concluído'
            : !available
            ? 'Miniprojeto · conclua as lições do Mundo'
            : hasDraft
            ? 'Miniprojeto · retomar código'
            : 'Miniprojeto · escreva e teste seu código',
      ),
      trailing: Icon(
        available ? Icons.chevron_right_rounded : Icons.lock_outline,
        color: available ? context.mint : context.muted,
      ),
      onTap: available ? () => _openProject(world, project) : null,
    );
  }

  Future<void> _openProject(String world, WorldProject project) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => WorldProjectScreen(
          project: project,
          initialCode: _store.projectCode(world),
          completed: _store.isProjectComplete(world),
          onSave: (code) => _store.saveProjectCode(world, code),
          onComplete: () => _store.completeProject(world),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _assessmentNode(String world, {required bool proficiency}) {
    final number = _worldNumber(world);
    final passed = (proficiency ? _store.proficientWorlds : _store.placedWorlds)
        .contains(world);
    return ListTile(
      key: ValueKey(
        'trail.${proficiency ? 'proficiency' : 'placement'}.$world',
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
      leading: _AssessmentEmblem(
        icon: _worldIcons[number - 1],
        accent: _worldColors[number - 1],
        tint: _worldSurfaces[number - 1],
      ),
      title: Text(
        proficiency
            ? 'Prova final do Mundo $number'
            : 'Prova para o Mundo $number',
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Text(
        passed
            ? 'Troféu conquistado'
            : proficiency
            ? 'Proficiência'
            : 'Nivelamento',
      ),
      trailing: Icon(passed ? Icons.check_circle_outline : Icons.chevron_right),
      onTap: passed
          ? null
          : () => _openPlacement(world, proficiency: proficiency),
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
                        Icon(
                          Icons.menu_book_outlined,
                          color: context.mint,
                          size: 38,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _unlockedCardsOnly
                              ? 'Nenhum Cartão de Bolso desbloqueado ainda.'
                              : 'Nenhum módulo disponível.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: context.muted),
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
                          style: TextStyle(
                            color: context.mint,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      for (final lesson in _phases(world))
                        if (!_unlockedCardsOnly || _store.isComplete(lesson.id))
                          Card(
                            color: context.surface,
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

  Widget _buildProfile() => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Resumo')),
            ButtonSegment(value: true, label: Text('Conquistas')),
          ],
          selected: {_showAchievements},
          onSelectionChanged: (selection) =>
              setState(() => _showAchievements = selection.single),
        ),
      ),
      Expanded(
        child: _showAchievements
            ? _buildAchievements()
            : _buildProfileSummary(),
      ),
    ],
  );

  Widget _buildAchievements() {
    final completed = _store.lessons.where(
      (lesson) => _store.isComplete(lesson.id),
    );
    final badges = [
      if (_worldOrder.every(_store.isWorldComplete))
        _achievement('Trilha de Java concluída', 'Todos os Mundos'),
      for (final world in _worldOrder) ...[
        if (worldProjects[world] case final project?
            when _store.isProjectComplete(world))
          _achievement(project.title, 'Miniprojeto concluído'),
        if (_store.proficientWorlds.contains(world))
          _achievement(_worldTitles[world]!, 'Prova final de proficiência'),
        if (_store.placedWorlds.contains(world))
          _achievement(_worldTitles[world]!, 'Prova de nivelamento'),
        if (_store.isWorldComplete(world))
          _achievement(_worldTitles[world]!, 'Mundo concluído'),
      ],
      for (final lesson in completed)
        _achievement(lesson.title, 'Lição concluída'),
    ];
    return ListView(
      key: const PageStorageKey('profile.achievements'),
      padding: const EdgeInsets.all(20),
      children: badges.isEmpty
          ? [
              const Text(
                'Conclua uma lição para conquistar seu primeiro troféu.',
              ),
            ]
          : badges,
    );
  }

  Widget _achievement(String title, String subtitle) => Card(
    color: context.surface,
    child: ListTile(
      leading: Icon(Icons.emoji_events_rounded, color: context.amber),
      title: Text(title),
      subtitle: Text(subtitle),
    ),
  );

  Widget _buildProfileSummary() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      CircleAvatar(
        radius: 36,
        backgroundColor: context.surface,
        foregroundColor: context.mint,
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
        icon: Icon(Icons.warning_amber_rounded, color: context.amber),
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
            style: FilledButton.styleFrom(
              backgroundColor: context.amber,
              foregroundColor: Theme.of(context).colorScheme.onSecondary,
            ),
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
        _tab = 0;
      });
      if (_trailScroll.hasClients) _trailScroll.jumpTo(0);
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
    color: context.surface,
    child: ListTile(
      leading: Icon(icon, color: context.amber),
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
  final String value;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Row(
        children: [
          Icon(icon, color: context.amber, size: 20),
          const SizedBox(width: 4),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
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
            Text(subtitle, style: TextStyle(color: context.muted)),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

class _AssessmentEmblem extends StatelessWidget {
  const _AssessmentEmblem({
    required this.icon,
    required this.accent,
    required this.tint,
  });

  final IconData icon;
  final Color accent;
  final Color tint;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: 68,
      height: 68,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CustomPaint(
              painter: _Hexagon(outline: accent, fill: tint),
              child: Center(child: Icon(icon, color: accent, size: 29)),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 1,
            child: CircleAvatar(
              radius: 13,
              backgroundColor: context.amber,
              foregroundColor: Theme.of(context).colorScheme.onSecondary,
              child: const Icon(Icons.emoji_events_rounded, size: 16),
            ),
          ),
        ],
      ),
    ),
  );
}

class _TrailNode extends StatelessWidget {
  const _TrailNode({
    super.key,
    required this.title,
    required this.icon,
    required this.accent,
    required this.tint,
    required this.current,
    required this.locked,
    required this.complete,
    required this.waived,
    required this.inProgress,
    required this.onPressed,
  });

  final String title;
  final IconData icon;
  final Color accent;
  final Color tint;
  final bool current;
  final bool locked;
  final bool complete;
  final bool waived;
  final bool inProgress;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final nodeColor = locked ? context.border : accent;
    final status = complete
        ? 'Concluída'
        : waived
        ? 'Liberada por prova'
        : locked
        ? 'Bloqueada'
        : inProgress
        ? 'Em andamento'
        : 'Disponível';
    return Semantics(
      button: true,
      label: '$title, ${status.toLowerCase()}',
      excludeSemantics: true,
      onTap: onPressed,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
          child: Row(
            children: [
              SizedBox(
                width: 51,
                height: 54,
                child: CustomPaint(
                  painter: _Hexagon(
                    outline: nodeColor,
                    fill: current && !locked
                        ? accent
                        : locked
                        ? context.surface
                        : tint,
                  ),
                  child: Center(
                    child: Icon(
                      complete
                          ? Icons.check_rounded
                          : locked
                          ? Icons.lock_outline_rounded
                          : current
                          ? Icons.play_arrow_rounded
                          : icon,
                      color: current && !locked
                          ? context.onAccent
                          : locked
                          ? context.muted
                          : accent,
                      size: 21,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      status,
                      style: TextStyle(color: context.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 18, color: context.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hexagon extends CustomPainter {
  const _Hexagon({required this.outline, required this.fill});
  final Color outline;
  final Color fill;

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
    canvas.drawPath(path, Paint()..color = fill);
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
      outline != old.outline || fill != old.fill;
}
