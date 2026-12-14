import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/progress_backup_panel.dart';
import 'package:java_gamificado/progress_backup_service.dart';

import 'course_fixture.dart';

class _BackupFixture extends CourseFixture {
  _BackupFixture(super.lessons);

  int restoreCount = 0;

  @override
  Future<Map<String, Object?>> readBackupData() async => {
    'userState': {
      'xp': 25,
      'day': 20000,
      'streak': 1,
      'dailyGoal': 15,
      'playground': 'class Main {}',
      'playgroundEdited': 1,
      'dailyReviewClaimDay': null,
    },
    'userProgress': [
      {
        'lessonId': lessons.single.id,
        'completed': 1,
        'xpAwarded': 25,
        'draft': null,
        'draftPayload': null,
        'draftSavedAt': null,
        'lives': 5,
      },
    ],
    'reviewItems': <Object?>[],
  };

  @override
  Future<void> restoreBackupData(Map<String, dynamic> data) async {
    restoreCount++;
  }
}

void main() {
  const channel = MethodChannel('com.marianacosta.java_gamificado/backup');
  testWidgets('QA-07 Perfil exibe prévia e grava somente após confirmação', (
    tester,
  ) async {
    final store = _BackupFixture([loadLesson('curriculum/1-1.json')]);
    final contents = await ProgressBackupService(store).exportJson();
    final messenger = tester.binding.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Uint8List? exported;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'export') {
        exported = call.arguments as Uint8List;
        return true;
      }
      expect(call.method, 'import');
      return utf8.encode(contents);
    });

    var notifications = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProgressBackupPanel(
            store: store,
            onRestored: () => notifications++,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Exportar Progresso'));
    await tester.pumpAndSettle();
    expect(exported, isNotNull);
    expect(
      ProgressBackupService(store).previewJson(utf8.decode(exported!)).xp,
      25,
    );

    await tester.tap(find.text('Importar Progresso'));
    await tester.pumpAndSettle();
    expect(find.text('25 XP'), findsOneWidget);
    expect(find.text('Fases concluídas: 1'), findsOneWidget);
    expect(find.text('Ofensiva salva: 1 dia'), findsOneWidget);
    expect(store.restoreCount, 0);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(store.restoreCount, 0);

    await tester.tap(find.text('Importar Progresso'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar importação'));
    await tester.pumpAndSettle();
    expect(store.restoreCount, 1);
    expect(notifications, 1);
  });
}
