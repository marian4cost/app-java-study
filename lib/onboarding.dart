import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme.dart';

typedef Choice = ({String title, String subtitle, IconData icon});
typedef Question = ({String key, String title, List<Choice> choices});

const _steps = <List<Question>>[
  [
    (
      key: 'goal',
      title: 'Qual é seu objetivo?',
      choices: [
        (
          title: 'Aprender do zero',
          subtitle: 'Comece com prática guiada.',
          icon: Icons.spa_outlined,
        ),
        (
          title: 'Praticar projetos',
          subtitle: 'Aplique Java em exemplos.',
          icon: Icons.code_rounded,
        ),
        (
          title: 'Evoluir carreira',
          subtitle: 'Crie uma rotina de prática.',
          icon: Icons.trending_up_rounded,
        ),
      ],
    ),
  ],
  [
    (
      key: 'minutes',
      title: 'Quanto tempo por dia?',
      choices: [
        (
          title: '10 minutos/dia',
          subtitle: 'Faça sessões curtas.',
          icon: Icons.timelapse,
        ),
        (
          title: '15 minutos/dia',
          subtitle: 'Combine lições e revisão.',
          icon: Icons.schedule,
        ),
        (
          title: '25 minutos/dia',
          subtitle: 'Reserve mais tempo para praticar.',
          icon: Icons.timer_outlined,
        ),
      ],
    ),
  ],
  [
    (
      key: 'style',
      title: 'Como você prefere aprender?',
      choices: [
        (
          title: 'Explicação rápida',
          subtitle: 'Veja o conceito em poucas linhas.',
          icon: Icons.bolt_outlined,
        ),
        (
          title: 'Exemplo prático',
          subtitle: 'Comece pelo código e sua saída.',
          icon: Icons.terminal_rounded,
        ),
        (
          title: 'Quiz e desafio',
          subtitle: 'Aprenda respondendo e testando.',
          icon: Icons.extension_outlined,
        ),
      ],
    ),
  ],
  [
    (
      key: 'social',
      title: 'Como você quer evoluir?',
      choices: [
        (
          title: 'Sozinho',
          subtitle: 'Acompanhe suas metas.',
          icon: Icons.person_outline,
        ),
        (
          title: 'Com comunidade',
          subtitle: 'Aprenda junto com outras pessoas.',
          icon: Icons.groups_outlined,
        ),
        (
          title: 'Ranking e desafios',
          subtitle: 'Compare seu progresso semanal.',
          icon: Icons.leaderboard_outlined,
        ),
      ],
    ),
    (
      key: 'level',
      title: 'Qual seu nível hoje?',
      choices: [
        (
          title: 'Começando agora',
          subtitle: 'Avance passo a passo.',
          icon: Icons.flag_outlined,
        ),
        (
          title: 'Já sei um pouco',
          subtitle: 'Revise o que já conhece.',
          icon: Icons.layers_outlined,
        ),
        (
          title: 'Quero desafio',
          subtitle: 'Pratique com questões extras.',
          icon: Icons.rocket_launch_outlined,
        ),
      ],
    ),
  ],
];

class Onboarding extends StatefulWidget {
  const Onboarding({
    super.key,
    required this.preferences,
    required this.onComplete,
  });

  final SharedPreferences preferences;
  final Future<bool> Function() onComplete;

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  static const _stepKey = 'onboarding.step';
  final _scroll = ScrollController();
  final _choices = <String, int>{};
  late int _step;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _step = (widget.preferences.getInt(_stepKey) ?? 0).clamp(0, 3);
    for (final question in _steps.expand((step) => step)) {
      final value = widget.preferences.getInt('onboarding.${question.key}');
      if (value != null && value >= 0 && value < question.choices.length) {
        _choices[question.key] = value;
      }
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _savePick(String key, int index) async {
    setState(() => _choices[key] = index);
    await widget.preferences.setInt('onboarding.$key', index);
  }

  Future<void> _move(int step) async {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _step = step);
    await widget.preferences.setInt(_stepKey, step);
  }

  Future<void> _continue() async {
    if (_step < _steps.length - 1) {
      await _move(_step + 1);
      return;
    }
    setState(() => _saving = true);
    final saved = await widget.onComplete();
    if (!saved && mounted) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível salvar. Tente novamente.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final questions = _steps[_step];
    final canContinue = questions.every(
      (question) => _choices.containsKey(question.key),
    );
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 0 && !_saving) _move(_step - 1);
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 22, 2),
                    child: Row(
                      children: [
                        if (_step > 0)
                          IconButton(
                            tooltip: 'Voltar',
                            onPressed: _saving ? null : () => _move(_step - 1),
                            icon: const Icon(Icons.arrow_back_rounded),
                          )
                        else
                          const Padding(
                            padding: EdgeInsets.all(12),
                            child: Icon(Icons.terminal_rounded, color: mint),
                          ),
                        const Text(
                          'Java em Prática',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const Spacer(),
                        Text(
                          '${_step + 1} de 4',
                          style: const TextStyle(color: muted),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
                      children: [
                        for (final question in questions) ...[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Text(
                              question.title,
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    height: 1.1,
                                  ),
                            ),
                          ),
                          for (
                            var index = 0;
                            index < question.choices.length;
                            index++
                          )
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _ChoiceTile(
                                choice: question.choices[index],
                                selected: _choices[question.key] == index,
                                onTap: _saving
                                    ? null
                                    : () => _savePick(question.key, index),
                              ),
                            ),
                          if (question != questions.last)
                            const SizedBox(height: 14),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < _steps.length; i++)
                              Container(
                                width: i == _step ? 20 : 8,
                                height: 8,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: i <= _step ? mint : border,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          onPressed: canContinue && !_saving ? _continue : null,
                          child: Text(_step == 3 ? 'Começar' : 'Continuar'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.choice,
    required this.selected,
    required this.onTap,
  });

  final Choice choice;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: selected ? mint : border),
    );
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? const Color(0xFF173C35) : surface,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(choice.icon, color: selected ? mint : muted, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        choice.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        choice.subtitle,
                        style: const TextStyle(color: muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(Icons.check_circle_outline, color: mint, size: 19),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
