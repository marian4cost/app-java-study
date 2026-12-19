import 'package:flutter/material.dart';

import 'java_runner.dart';
import 'theme.dart';
import 'world_project.dart';

class WorldProjectScreen extends StatefulWidget {
  const WorldProjectScreen({
    super.key,
    required this.project,
    this.initialCode,
    required this.completed,
    required this.onSave,
    required this.onComplete,
    this.runner = const Judge0JavaRunner(),
  });

  final WorldProject project;
  final String? initialCode;
  final bool completed;
  final Future<void> Function(String) onSave;
  final Future<void> Function() onComplete;
  final JavaRunner runner;

  @override
  State<WorldProjectScreen> createState() => _WorldProjectScreenState();
}

class _WorldProjectScreenState extends State<WorldProjectScreen> {
  late final TextEditingController _editor = TextEditingController(
    text: widget.initialCode ?? widget.project.starterCode,
  );
  static const _sourceLimit = 32768;
  final _codeFocus = FocusNode();
  final List<_CaseResult?> _results = [];
  Future<void> _saveQueue = Future<void>.value();
  bool _running = false;
  bool _saving = false;
  bool _saveFailed = false;
  late bool _completed = widget.completed;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _results.addAll(
      List<_CaseResult?>.filled(widget.project.cases.length, null),
    );
  }

  @override
  void dispose() {
    _codeFocus.dispose();
    _editor.dispose();
    super.dispose();
  }

  void _onChanged() {
    final code = _editor.text;
    setState(() {
      _saving = true;
      _saveFailed = false;
      _notice = null;
      for (var i = 0; i < _results.length; i++) {
        _results[i] = null;
      }
    });
    _saveQueue = _saveQueue
        .catchError((Object _) {})
        .then((_) => widget.onSave(code))
        .then((_) {
          if (mounted && _editor.text == code) setState(() => _saving = false);
        })
        .catchError((Object error) {
          if (mounted && _editor.text == code) {
            setState(() {
              _saving = false;
              _saveFailed = true;
              _notice =
                  'Não foi possível salvar agora. O código continua no editor.';
            });
          }
        });
  }

  void _insert(String symbol) {
    final current = _editor.value;
    final selected = current.selection;
    final start = selected.isValid ? selected.start : current.text.length;
    final end = selected.isValid ? selected.end : start;
    if (current.text.length - (end - start) + symbol.length > _sourceLimit) {
      return;
    }
    _editor.value = TextEditingValue(
      text: current.text.replaceRange(start, end, symbol),
      selection: TextSelection.collapsed(offset: start + symbol.length),
    );
    _onChanged();
    _codeFocus.requestFocus();
  }

  Future<void> _run({int? singleCase}) async {
    if (_running) return;
    final source = _editor.text;
    _codeFocus.unfocus();
    final indices = singleCase == null
        ? Iterable<int>.generate(widget.project.cases.length)
        : [singleCase];
    setState(() {
      _running = true;
      _notice = null;
      for (final index in indices) {
        _results[index] = null;
      }
    });
    try {
      await _saveQueue;
      if (!mounted) return;
      if (_saveFailed) {
        await widget.onSave(source);
        if (!mounted) return;
        _saveFailed = false;
      }
      for (final index in indices) {
        if (!await _executeCase(index, source)) return;
      }
      if (!_completed && _results.every((entry) => entry?.passed == true)) {
        await widget.onComplete();
        if (mounted) {
          setState(() {
            _completed = true;
            _notice = 'Todos os casos passaram. Projeto concluído!';
          });
        }
      } else if (mounted) {
        setState(
          () => _notice = singleCase == null
              ? 'Todos os casos passaram.'
              : 'Caso ${singleCase + 1} aprovado.',
        );
      }
    } on JavaRunException catch (error) {
      if (mounted) {
        setState(() => _notice = '${error.message} Seu rascunho foi mantido.');
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _notice = _saveFailed
              ? 'Não foi possível salvar. Seu código continua no editor.'
              : 'Não foi possível concluir agora. Seu rascunho foi mantido.',
        );
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<bool> _executeCase(int index, String source) async {
    final test = widget.project.cases[index];
    final result = await widget.runner.run(source, stdin: test.input);
    if (!mounted) return false;
    final output = result.stdout.trimRight();
    final pass = result.status == 3 && output == test.expected.trimRight();
    setState(() {
      _results[index] = _CaseResult(
        passed: pass,
        output: _preview(output),
        detail: _resultDetail(result, pass, test.diagnosis),
      );
      if (!pass && result.status == 3) {
        _notice = _differenceDiagnosis(output, test.expected, test.diagnosis);
      }
    });
    return pass;
  }

  String _differenceDiagnosis(
    String actual,
    String expected,
    String diagnosis,
  ) {
    final actualLines = actual.split('\n');
    final expectedLines = expected.trimRight().split('\n');
    for (var i = 0; i < actualLines.length || i < expectedLines.length; i++) {
      final got = i < actualLines.length ? actualLines[i] : '(linha ausente)';
      final want = i < expectedLines.length
          ? expectedLines[i]
          : '(sem linha esperada)';
      if (got != want) {
        return 'Diferença na linha ${i + 1}: esperado "$want", recebido "${_preview(got, limit: 160)}". $diagnosis';
      }
    }
    return diagnosis;
  }

  String _preview(String value, {int limit = 2600}) =>
      value.length <= limit ? value : '${value.substring(0, limit)}…';

  String _resultDetail(JavaRunResult result, bool passed, String diagnosis) {
    if (passed) return 'Saída correta.';
    if (result.status == 6) {
      final message = result.compilerOutput.isNotEmpty
          ? result.compilerOutput
          : result.stderr;
      return message.isEmpty
          ? 'Erro de compilação.'
          : 'Erro de compilação\n${_preview(message)}';
    }
    if (result.status == 5) {
      return 'Tempo limite do programa. Verifique se há um laço que não termina.';
    }
    if (result.status != 3) {
      return [
        result.summary,
        if (result.stderr.isNotEmpty) _preview(result.stderr),
      ].join('\n');
    }
    return diagnosis;
  }

  @override
  Widget build(BuildContext context) {
    final project = widget.project;
    return Scaffold(
      appBar: AppBar(title: Text(project.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            _completed ? 'Projeto concluído' : 'Desafio',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          Text(project.objective, style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 12),
          _infoCard('Exemplo', project.example),
          const SizedBox(height: 8),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Dicas'),
            children: [
              for (final (i, hint) in project.hints.indexed)
                ListTile(leading: Text('${i + 1}'), title: Text(hint)),
            ],
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final symbol in [
                  '{',
                  '}',
                  '(',
                  ')',
                  ';',
                  '[',
                  ']',
                  '"',
                  '=',
                ])
                  TextButton(
                    onPressed: _running ? null : () => _insert(symbol),
                    child: Text(symbol),
                  ),
              ],
            ),
          ),
          TextField(
            key: const ValueKey('worldProject.editor'),
            controller: _editor,
            focusNode: _codeFocus,
            maxLength: _sourceLimit,
            onChanged: (_) => _onChanged(),
            minLines: 12,
            maxLines: 30,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.multiline,
            readOnly: _running,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              height: 1.4,
            ),
            decoration: InputDecoration(
              labelText: 'Seu programa Java',
              counterText: '',
              helperText: _saving
                  ? 'Salvando rascunho…'
                  : 'O rascunho é salvo enquanto você edita.',
              border: const OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
          ),
          if (_notice != null) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(_notice!, key: const ValueKey('worldProject.notice')),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('worldProject.runAll'),
            onPressed: _running ? null : () => _run(),
            icon: _running
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow),
            label: Text(_running ? 'EXECUTANDO…' : 'VALIDAR TODOS OS CASOS'),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Ao executar, o código e a entrada do caso são enviados ao executor Java'
              '${widget.runner is Judge0JavaRunner ? ' ${(widget.runner as Judge0JavaRunner).javaVersion}' : ''}.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'CASOS DE AVALIAÇÃO',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          for (var i = 0; i < project.cases.length; i++) _caseTile(i),
        ],
      ),
    );
  }

  Widget _infoCard(String title, String body) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          SelectableText(body),
        ],
      ),
    ),
  );

  Widget _caseTile(int index) {
    final test = widget.project.cases[index];
    final result = _results[index];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Caso ${index + 1}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                if (result != null)
                  Icon(
                    result.passed ? Icons.check_circle : Icons.error_outline,
                    color: result.passed
                        ? context.successInk
                        : context.errorColor,
                  ),
              ],
            ),
            Text(
              'Entrada: ${test.input.trim().isEmpty ? '(vazia)' : test.input.trim()}',
            ),
            Text('Esperado: ${test.expected}'),
            if (result != null) ...[
              const Divider(),
              Text(
                result.passed ? 'Passou' : result.detail,
                style: TextStyle(
                  color: result.passed ? context.successInk : null,
                ),
              ),
              if (!result.passed && result.output.isNotEmpty)
                Text('Sua saída: ${result.output}'),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _running ? null : () => _run(singleCase: index),
                child: Text(_running ? 'AGUARDE' : 'EXECUTAR CASO'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CaseResult {
  const _CaseResult({
    required this.passed,
    required this.output,
    required this.detail,
  });
  final bool passed;
  final String output;
  final String detail;
}
