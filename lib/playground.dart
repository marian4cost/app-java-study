import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'course_store.dart';
import 'theme.dart';

class Playground extends StatefulWidget {
  const Playground({super.key, required this.store});

  final CourseStore store;

  @override
  State<Playground> createState() => _PlaygroundState();
}

class _PlaygroundState extends State<Playground> {
  static const _tokens = ['{', '}', '(', ')', ';', '[', ']', '"', "'"];
  static const _example =
      'class Main {\n'
      '  public static void main(String[] args) {\n'
      '    System.out.println("Olá, Java!");\n'
      '  }\n'
      '}\n';

  late final _editor = TextEditingController(text: widget.store.playground);
  final _focus = FocusNode();
  late String _saved;

  @override
  void initState() {
    super.initState();
    _saved = _editor.text;
    _editor.addListener(_persist);
  }

  void _persist() {
    if (_saved == _editor.text) return;
    _saved = _editor.text;
    unawaited(widget.store.setPlayground(_saved));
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

  @override
  void dispose() {
    _editor.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
        child: Column(
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Rascunho Java',
                    style: TextStyle(color: mint, fontWeight: FontWeight.w800),
                  ),
                ),
                ValueListenableBuilder(
                  valueListenable: _editor,
                  builder: (context, value, _) => TextButton(
                    onPressed: value.text.isEmpty
                        ? () => _insert(_example)
                        : null,
                    child: const Text('Inserir exemplo'),
                  ),
                ),
                IconButton(
                  tooltip: 'Copiar código',
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: _editor.text));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Código copiado.')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_outlined, size: 20),
                ),
              ],
            ),
            Expanded(
              child: TextField(
                key: const ValueKey('playground.editor'),
                focusNode: _focus,
                controller: _editor,
                autocorrect: false,
                enableSuggestions: false,
                smartDashesType: SmartDashesType.disabled,
                smartQuotesType: SmartQuotesType.disabled,
                keyboardType: TextInputType.multiline,
                textAlignVertical: TextAlignVertical.top,
                maxLines: null,
                expands: true,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 14,
                  height: 1.45,
                ),
                decoration: const InputDecoration(
                  hintText: 'Escreva seu código Java…',
                  filled: true,
                  fillColor: codeBackground,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final token in _tokens)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: mint,
                          minimumSize: const Size(44, 44),
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () => _insert(token),
                        child: Text(
                          token,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (!keyboardOpen)
              const Padding(
                padding: EdgeInsets.only(top: 3),
                child: Text(
                  'Editor offline · a execução Java ainda não está disponível',
                  style: TextStyle(color: muted, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
