import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'course_store.dart';
import 'java_runner.dart';
import 'theme.dart';

class PlaygroundSample {
  const PlaygroundSample(this.code, {this.stdin = ''});
  final String code;
  final String stdin;
}

class Playground extends StatefulWidget {
  const Playground({
    super.key,
    required this.store,
    this.sample,
    this.runner = const Judge0JavaRunner(),
  });

  final CourseStore store;
  final PlaygroundSample? sample;
  final JavaRunner runner;

  @override
  State<Playground> createState() => _PlaygroundState();
}

class _PlaygroundState extends State<Playground> {
  static const _tokens = ['{', '}', '(', ')', ';', '[', ']', '"', "'", '='];
  static const _template =
      'public class Main {\n'
      '    public static void main(String[] args) {\n'
      '        System.out.println("Olá, Java!");\n'
      '    }\n'
      '}\n';
  static const _codeStyle = TextStyle(
    fontFamily: 'monospace',
    fontSize: 14,
    height: 1.45,
  );
  static const _editorPadding = EdgeInsets.fromLTRB(8, 10, 8, 12);

  late final _editor = TextEditingController(
    text: widget.store.hasPlaygroundDraft ? widget.store.playground : _template,
  );
  final _stdin = TextEditingController();
  final _focus = FocusNode();
  final _editorScroll = ScrollController();
  late String _saved;
  JavaRunResult? _result;
  String? _error;
  bool _running = false;
  bool _debouncing = false;
  bool _showInput = false;
  bool _hasLocalEdits = false;
  int _exampleGeneration = 0;
  PlaygroundSample? _previousDraft;
  PlaygroundSample? _pendingSample;
  Timer? _runDebounce;

  @override
  void initState() {
    super.initState();
    _saved = _editor.text;
    _editor.addListener(_persist);
  }

  @override
  void didUpdateWidget(covariant Playground oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sample = widget.sample;
    if (sample != null && !identical(sample, oldWidget.sample)) {
      _pendingSample = sample;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _confirmSample(sample);
      });
    }
  }

  Future<void> _confirmSample(PlaygroundSample sample) async {
    final hasUnsavedDraft = _hasLocalEdits || _stdin.text.isNotEmpty;
    if (hasUnsavedDraft) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Substituir o código atual?'),
          content: const Text(
            'Seu código e a entrada do Playground serão preservados para você restaurar depois.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Continuar editando'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Usar exemplo'),
            ),
          ],
        ),
      );
      if (!mounted || !identical(_pendingSample, sample)) {
        return;
      }
      if (replace != true) {
        _pendingSample = null;
        return;
      }
    }
    _pendingSample = null;
    setState(() {
      _previousDraft = PlaygroundSample(_editor.text, stdin: _stdin.text);
      _applySample(sample);
    });
  }

  void _applySample(PlaygroundSample sample) {
    _saved = sample.code;
    _exampleGeneration++;
    _editor.value = TextEditingValue(
      text: sample.code,
      selection: const TextSelection.collapsed(offset: 0),
    );
    _stdin.text = sample.stdin;
    _showInput = sample.stdin.isNotEmpty;
    _result = null;
    _error = null;
    if (_editorScroll.positions.length == 1) _editorScroll.jumpTo(0);
  }

  void _persist() {
    if (_saved == _editor.text) return;
    _saved = _editor.text;
    _hasLocalEdits = true;
    unawaited(_saveCode(_saved));
  }

  Future<void> _saveCode(String code) async {
    await widget.store.setPlayground(code);
    if (mounted && _editor.text == code) _hasLocalEdits = false;
  }

  void _insert(String text) {
    final value = _editor.value;
    final selection = value.selection;
    final start = selection.isValid ? selection.start : value.text.length;
    final end = selection.isValid ? selection.end : start;
    _editor.value = TextEditingValue(
      text: value.text.replaceRange(start, end, text),
      selection: TextSelection.collapsed(offset: start + text.length),
    );
    _focus.requestFocus();
  }

  Future<void> _run() async {
    if (_running || _debouncing) return;
    setState(() => _debouncing = true);
    _runDebounce?.cancel();
    _runDebounce = Timer(const Duration(milliseconds: 300), () {
      _runDebounce = null;
      if (!mounted) return;
      setState(() => _debouncing = false);
      unawaited(_execute());
    });
  }

  Future<void> _execute() async {
    if (_running) return;
    final generation = _exampleGeneration;
    FocusScope.of(context).unfocus();
    setState(() {
      _running = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await widget.runner.run(_editor.text, stdin: _stdin.text);
      if (mounted && generation == _exampleGeneration) {
        setState(() => _result = result);
      }
    } on JavaRunException catch (error) {
      if (mounted && generation == _exampleGeneration) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  void dispose() {
    _runDebounce?.cancel();
    _editor.dispose();
    _stdin.dispose();
    _focus.dispose();
    _editorScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, _) => _buildBody(
      context,
      keyboardOpen: View.of(context).viewInsets.bottom > 0,
    ),
  );

  Widget _buildBody(BuildContext context, {required bool keyboardOpen}) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: context.accentSurface,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 2,
                  runSpacing: 0,
                  children: [
                    ValueListenableBuilder(
                      valueListenable: _editor,
                      builder: (context, value, _) {
                        final waiting = _running || _debouncing;
                        final execute = waiting || value.text.trim().isEmpty
                            ? null
                            : _run;
                        const icon = Icon(Icons.play_arrow_rounded, size: 18);
                        return keyboardOpen
                            ? IconButton.filled(
                                tooltip: waiting
                                    ? 'Executando…'
                                    : 'Executar no servidor',
                                onPressed: execute,
                                icon: icon,
                              )
                            : FilledButton.icon(
                                onPressed: execute,
                                icon: icon,
                                label: Text(
                                  waiting ? 'Executando…' : 'EXECUTAR',
                                ),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(48, 42),
                                ),
                              );
                      },
                    ),
                    IconButton(
                      tooltip: 'Entrada padrão',
                      isSelected: _showInput,
                      onPressed: _running || _debouncing
                          ? null
                          : () => setState(() => _showInput = !_showInput),
                      icon: const Icon(Icons.input_rounded, size: 21),
                      color: _showInput ? context.mint : context.muted,
                    ),
                    IconButton(
                      tooltip: 'Copiar código',
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: _editor.text),
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Código copiado.')),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_outlined, size: 20),
                    ),
                    if (_previousDraft != null)
                      IconButton(
                        tooltip: 'Restaurar rascunho anterior',
                        onPressed: _running || _debouncing
                            ? null
                            : () => setState(() {
                                final previous = _previousDraft!;
                                _previousDraft = null;
                                _applySample(previous);
                                _hasLocalEdits = true;
                                unawaited(_saveCode(previous.code));
                              }),
                        icon: const Icon(Icons.undo_rounded, size: 20),
                      ),
                  ],
                ),
              ),
            ),
            if (!keyboardOpen) _buildExecutionDisclosure(context),
            if (_showInput)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: TextField(
                  key: const ValueKey('playground.stdin'),
                  controller: _stdin,
                  readOnly: _running || _debouncing,
                  maxLines: 2,
                  style: _codeStyle,
                  decoration: const InputDecoration(
                    labelText: 'Entrada (stdin)',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            Expanded(
              key: const ValueKey('playground.code-region'),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: keyboardOpen ? 0 : 28),
                    child: _buildEditor(context),
                  ),
                  if (!keyboardOpen)
                    Positioned(
                      top: 2,
                      left: 8,
                      child: Text(
                        'MAIN.JAVA',
                        style: TextStyle(
                          color: context.mint,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            _buildTokens(context),
            if (!keyboardOpen) _buildConsole(context),
          ],
        ),
      ),
    );
  }

  Widget _buildExecutionDisclosure(BuildContext context) {
    final version = widget.runner is Judge0JavaRunner
        ? (widget.runner as Judge0JavaRunner).javaVersion
        : 'não informado';
    const notice =
        'O código e a entrada (stdin) são enviados ao servidor de compilação apenas para execução.';
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 4),
      child: Semantics(
        label: 'Java $version. $notice',
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Java $version',
                style: TextStyle(color: context.mint, fontSize: 11),
              ),
              Text(
                notice,
                style: TextStyle(color: context.muted, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditor(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: codeBackground,
        border: Border.all(color: context.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gutter = 38.0;
          final scaler = MediaQuery.textScalerOf(context);
          return Row(
            children: [
              SizedBox(
                width: gutter,
                height: double.infinity,
                child: ExcludeSemantics(
                  child: ClipRect(
                    child: CustomPaint(
                      painter: _LineNumbers(
                        editor: _editor,
                        scroll: _editorScroll,
                        textWidth:
                            (constraints.maxWidth -
                                    gutter -
                                    _editorPadding.horizontal)
                                .clamp(1, double.infinity)
                                .toDouble(),
                        style: _codeStyle.copyWith(color: codeForeground),
                        mutedColor: context.muted,
                        textScaler: scaler,
                        inset: _editorPadding.top,
                      ),
                    ),
                  ),
                ),
              ),
              VerticalDivider(width: 1, color: context.border),
              Expanded(
                child: TextField(
                  key: const ValueKey('playground.editor'),
                  focusNode: _focus,
                  controller: _editor,
                  scrollController: _editorScroll,
                  readOnly: _running || _debouncing,
                  textDirection: TextDirection.ltr,
                  autocorrect: false,
                  enableSuggestions: false,
                  smartDashesType: SmartDashesType.disabled,
                  smartQuotesType: SmartQuotesType.disabled,
                  keyboardType: TextInputType.multiline,
                  textAlignVertical: TextAlignVertical.top,
                  maxLines: null,
                  expands: true,
                  cursorColor: codeForeground,
                  style: _codeStyle.copyWith(color: codeForeground),
                  decoration: const InputDecoration(
                    hintText: 'Escreva seu código Java…',
                    hintStyle: TextStyle(color: Color(0xFFBCC4C1)),
                    contentPadding: _editorPadding,
                    border: InputBorder.none,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTokens(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final token in _tokens)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: OutlinedButton(
              key: ValueKey('playground.token.$token'),
              onPressed: _running || _debouncing ? null : () => _insert(token),
              style: OutlinedButton.styleFrom(
                foregroundColor: context.mint,
                minimumSize: const Size(44, 44),
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Tooltip(
                message: 'Inserir $token',
                child: Text(token, style: _codeStyle.copyWith(fontSize: 16)),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _buildConsole(BuildContext context) {
    final result = _result;
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: result?.status == 3 ? context.successSurface : context.surface,
        border: Border.all(color: context.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 155),
        child: SingleChildScrollView(
          child: Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Console',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (result?.executionSeconds case final seconds?)
                      Text(
                        '${(seconds * 1000).toStringAsFixed(0)} ms',
                        semanticsLabel:
                            'Tempo de execução em milissegundos: ${(seconds * 1000).round()}',
                        style: TextStyle(color: context.muted),
                      ),
                  ],
                ),
                if (_running)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: LinearProgressIndicator(),
                  )
                else if (_error case final error?)
                  Text(error, style: TextStyle(color: context.errorColor))
                else if (result != null) ...[
                  Text(
                    result.summary,
                    style: TextStyle(
                      color: result.status == 3
                          ? context.successInk
                          : context.errorColor,
                    ),
                  ),
                  if (result.stdout.isNotEmpty)
                    _output(context, 'stdout', result.stdout),
                  if (result.stderr.isNotEmpty)
                    _output(context, 'stderr', result.stderr),
                  if (result.compilerOutput.isNotEmpty)
                    _output(context, 'Compilação', result.compilerOutput),
                  if (result.status == 3 &&
                      result.stdout.isEmpty &&
                      result.stderr.isEmpty)
                    Text(
                      'O programa terminou sem saída.',
                      style: TextStyle(color: context.muted),
                    ),
                ] else
                  Text(
                    'EXECUTAR envia seu código ao compilador remoto.',
                    style: TextStyle(color: context.muted, fontSize: 12),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _output(BuildContext context, String title, String text) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(color: context.muted, fontSize: 11)),
        SelectableText(text, style: _codeStyle.copyWith(fontSize: 12)),
      ],
    ),
  );
}

class _LineNumbers extends CustomPainter {
  _LineNumbers({
    required this.editor,
    required this.scroll,
    required this.textWidth,
    required this.style,
    required this.mutedColor,
    required this.textScaler,
    required this.inset,
  }) : super(repaint: Listenable.merge([editor, scroll]));

  final TextEditingController editor;
  final ScrollController scroll;
  final double textWidth;
  final TextStyle style;
  final Color mutedColor;
  final TextScaler textScaler;
  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    final text = editor.text;
    final code = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout(maxWidth: textWidth);
    final label = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    );
    final position = scroll.positions.lastOrNull;
    final offset = position != null && position.hasPixels
        ? position.pixels
        : 0.0;
    var start = 0;
    var line = 1;
    while (start <= text.length) {
      final y =
          code.getOffsetForCaret(TextPosition(offset: start), Rect.zero).dy +
          inset -
          offset;
      if (y > size.height) break;
      if (y >= -code.preferredLineHeight) {
        label.text = TextSpan(
          text: '$line',
          style: style.copyWith(color: mutedColor),
        );
        label.layout(maxWidth: size.width);
        label.paint(canvas, Offset(size.width - label.width - 7, y));
      }
      final newline = text.indexOf('\n', start);
      if (newline == -1) break;
      start = newline + 1;
      line++;
    }
    label.dispose();
    code.dispose();
  }

  @override
  bool shouldRepaint(_LineNumbers oldDelegate) =>
      oldDelegate.editor != editor ||
      oldDelegate.scroll != scroll ||
      oldDelegate.textWidth != textWidth ||
      oldDelegate.style != style ||
      oldDelegate.mutedColor != mutedColor ||
      oldDelegate.textScaler != textScaler ||
      oldDelegate.inset != inset;
}
