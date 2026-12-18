import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'course_store.dart';
import 'progress_backup_service.dart';
import 'theme.dart';

class ProgressBackupPanel extends StatefulWidget {
  const ProgressBackupPanel({
    super.key,
    required this.store,
    required this.onRestored,
  });

  final CourseStore store;
  final VoidCallback onRestored;

  @override
  State<ProgressBackupPanel> createState() => _ProgressBackupPanelState();
}

class _ProgressBackupPanelState extends State<ProgressBackupPanel> {
  static const _channel = MethodChannel(
    'com.marianacosta.java_gamificado/backup',
  );

  bool _busy = false;

  Future<void> _start({required bool importing}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final service = ProgressBackupService(widget.store);
    try {
      if (importing) {
        final bytes = await _channel.invokeMethod<Uint8List>('import');
        if (bytes == null || !mounted) return;
        final content = utf8.decode(bytes);
        final preview = service.previewJson(content);
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const Text('Importar este backup?'),
            content: SingleChildScrollView(
              child: ListBody(
                children: [
                  Text('${preview.xp} XP'),
                  Text(
                    'Ofensiva salva: ${preview.streak} ${preview.streak == 1 ? 'dia' : 'dias'}',
                  ),
                  Text('Fases concluídas: ${preview.completedPhases}'),
                  Text(
                    'Exportado em ${MaterialLocalizations.of(dialog).formatShortDate(preview.exportedAt.toLocal())}',
                  ),
                  if (preview.inactiveReviewItems > 0)
                    Text(
                      'Questões de versões anteriores: ${preview.inactiveReviewItems}',
                    ),
                  const SizedBox(height: 12),
                  const Text(
                    'A importação substituirá o progresso e os rascunhos deste aparelho. '
                    'Para guardar o estado atual, cancele e exporte um backup.',
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text('Confirmar importação'),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
        await service.restore(preview);
        if (!mounted) return;
        widget.onRestored();
        _showMessage('Progresso importado.');
      } else {
        final json = await service.exportJson();
        if (!mounted) return;
        final saved = await _channel.invokeMethod<bool>(
          'export',
          utf8.encode(json),
        );
        if (saved == true && mounted) _showMessage('Backup exportado.');
      }
    } on FormatException {
      if (mounted) {
        _showMessage(
          'Backup inválido, incompatível ou com falha de integridade.',
        );
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      _showMessage(error.message ?? 'Não foi possível acessar os arquivos.');
    } catch (_) {
      if (mounted) _showMessage('Não foi possível concluir o backup.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final supported = defaultTargetPlatform == TargetPlatform.android;
    return Card(
      color: context.surface,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Backup e Migração de Progresso',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              supported
                  ? 'Salve seu progresso em um arquivo JSON. O arquivo inclui seu código do Playground. Guarde-o em um local privado.'
                  : 'A seleção de arquivos para backup está disponível no Android.',
            ),
            if (supported) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _start(importing: false),
                icon: const Icon(Icons.save_alt_rounded),
                label: const Text('Exportar Progresso'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _start(importing: true),
                icon: const Icon(Icons.file_open_outlined),
                label: const Text('Importar Progresso'),
              ),
              if (_busy)
                Semantics(
                  liveRegion: true,
                  child: const Text('Operação de backup em andamento.'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
