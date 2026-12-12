import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'learning_progress.dart';
import 'lesson_content.dart';
import 'theme.dart';

class Trail extends StatefulWidget {
  const Trail({
    super.key,
    required this.preferences,
    this.openLesson,
    this.lesson,
  });

  final SharedPreferences preferences;
  final Future<void> Function(BuildContext context)? openLesson;
  final LessonContent? lesson;

  @override
  State<Trail> createState() => _TrailState();
}

class _TrailState extends State<Trail> {
  int _tab = 0;

  static const _topics = [
    (
      label: 'Pilhas',
      detail: 'LIFO · push, peek e pop',
      icon: Icons.layers_outlined,
      offset: 0.0,
    ),
    (
      label: 'Filas',
      detail: 'FIFO · entrada e saída',
      icon: Icons.linear_scale_rounded,
      offset: 1.0,
    ),
    (
      label: 'Listas encadeadas',
      detail: 'Nós e referências',
      icon: Icons.account_tree_outlined,
      offset: -1.0,
    ),
    (
      label: 'Recursividade',
      detail: 'Casos-base e chamadas',
      icon: Icons.repeat_rounded,
      offset: 0.0,
    ),
  ];

  late final _progress = LearningProgress(widget.preferences);
  bool get _completed => _progress.completed;
  int get _xp => _progress.xp;

  Future<void> _showTopic(int index) async {
    final topic = _topics[index];
    if (index != 0) {
      await _showDetails(
        topic.label,
        topic.detail,
        const Text('Conteúdo previsto para uma próxima etapa do curso.'),
      );
      return;
    }
    final start = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      backgroundColor: surface,
      builder: (sheet) => _SheetBody(
        title: widget.lesson?.title ?? 'Pilhas e o topo',
        subtitle: 'LIFO · ${widget.lesson?.minutes ?? 4} min',
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: amber),
            onPressed: widget.openLesson == null
                ? null
                : () => Navigator.pop(sheet, true),
            child: Text(
              widget.preferences.containsKey(widget.lesson?.draftKey ?? '')
                  ? 'Retomar lição'
                  : _completed
                  ? 'Revisar lição'
                  : 'Começar +${widget.lesson?.xp ?? 25} XP',
            ),
          ),
        ),
      ),
    );
    if (start == true && mounted) {
      await widget.openLesson?.call(context);
      if (mounted) setState(() {});
    }
  }

  Future<void> _showDetails(String title, String subtitle, Widget child) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: surface,
      isScrollControlled: true,
      builder: (_) => SingleChildScrollView(
        child: _SheetBody(title: title, subtitle: subtitle, child: child),
      ),
    );
  }

  void _showCard() {
    final lesson = widget.lesson;
    _showDetails(
      'Cartão de Bolso',
      'Pilhas · LIFO',
      _completed && lesson != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lesson.pocketCard['title'] as String,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                for (final text
                    in (lesson.pocketCard['bullets'] as List).cast<String>())
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('• $text'),
                  ),
                Text(
                  'DevNotes · seção ${lesson.source['section']} · pp. ${(lesson.source['pages'] as List).join('–')}',
                  style: const TextStyle(color: muted),
                ),
              ],
            )
          : const Text('Conclua a lição de Pilhas para liberar o resumo.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    const labels = ['Trilha', 'Ranking', 'Perfil', 'Cartões', 'Playground'];
    const icons = [
      Icons.code_rounded,
      Icons.leaderboard_outlined,
      Icons.person_outline_rounded,
      Icons.lightbulb_outline_rounded,
      Icons.terminal_rounded,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _tab == 0 ? 'Java' : labels[_tab],
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          if (_tab == 0) ...[
            _Metric(
              icon: Icons.local_fire_department_outlined,
              label: 'Ofensiva',
              value: _progress.streak,
            ),
            const SizedBox(width: 12),
            _Metric(
              icon: Icons.coffee_outlined,
              label: 'Cafés',
              value: _progress.coffees,
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Guia da fase',
              onPressed: _showCard,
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
          _buildInfo(
            Icons.leaderboard_outlined,
            'Seu XP nesta versão',
            '$_xp XP · Estatísticas locais',
          ),
          _buildInfo(
            Icons.person_outline,
            'Estudante de Java',
            '$_xp XP · ${_completed ? 1 : 0} lição concluída',
          ),
          _buildInfo(
            Icons.lightbulb_outline,
            'Cartões de Bolso',
            _completed
                ? 'Resumo de Pilhas disponível'
                : 'Resumo de Pilhas bloqueado',
            action: OutlinedButton(
              onPressed: _showCard,
              child: const Text('Pilhas · LIFO'),
            ),
          ),
          _buildInfo(
            Icons.terminal_rounded,
            'Playground Java',
            'O editor e a execução de código serão implementados em uma próxima etapa.',
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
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
    const nodeHeight = 130.0;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: amber,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'MUNDO 5 · FASE 1',
                              style: TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                                letterSpacing: 1,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Estruturas de Dados 1',
                              style: TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w900,
                                fontSize: 21,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cartão de Bolso da fase',
                        onPressed: _showCard,
                        icon: const Icon(Icons.menu_book_outlined, color: ink),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                key: const PageStorageKey('trail.scroll'),
                padding: const EdgeInsets.only(top: 8, bottom: 14),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final scale =
                        MediaQuery.textScalerOf(context).scale(14) / 14;
                    final nodeSpacing =
                        nodeHeight + (scale - 1).clamp(0, 2) * 28;
                    final points = [
                      for (var i = 0; i < _topics.length; i++)
                        Offset(
                          width * (.5 + _topics[i].offset * .21),
                          i * nodeSpacing + 38,
                        ),
                    ];
                    return SizedBox(
                      width: width,
                      height: nodeSpacing * _topics.length,
                      child: CustomPaint(
                        painter: _TrailLinks(points),
                        child: Stack(
                          children: [
                            for (var i = 0; i < _topics.length; i++)
                              Positioned(
                                width: 144,
                                left: points[i].dx - 72,
                                top: points[i].dy - 38,
                                child: _TrailNode(
                                  title: _topics[i].label,
                                  icon: _topics[i].icon,
                                  locked: i != 0,
                                  complete: i == 0 && _completed,
                                  onPressed: () => _showTopic(i),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfo(
    IconData icon,
    String title,
    String body, {
    Widget? action,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            Icon(icon, size: 36, color: mint),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: const TextStyle(color: muted),
            ),
            if (action != null) ...[const SizedBox(height: 12), action],
          ],
        ),
      ),
    );
  }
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
