import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/course_store.dart';
import 'package:java_gamificado/lesson_content.dart';
import 'package:java_gamificado/progress_backup_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'course_store_test.dart' show sampleLessons;

void main() {
  sqfliteFfiInit();

  late Directory directory;
  late List<LessonContent> lessons;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('progress-backup-');
    lessons = sampleLessons();
  });

  tearDown(() async {
    await directory.delete(recursive: true);
  });

  Future<CourseStore> openStore(String name) => CourseStore.open(
    factory: databaseFactoryFfi,
    path: '${directory.path}/$name.db',
    lessons: lessons,
  );

  test(
    'exports, previews, and restores all progress without duplication',
    () async {
      final original = await openStore('original');
      await original.complete(lessons.first);
      await original.setDailyGoal(25);
      await original.setPlayground('class Main {}');
      await original.saveDraft(
        lessons[1],
        '{"card":1,"guided":true}',
        lives: 3,
      );
      await original.recordReviewAttempt(
        lessons.first,
        lessons.first.exercises.first,
        correct: false,
      );
      final service = ProgressBackupService(original);
      final contents = await service.exportJson(
        now: DateTime.utc(2026, 12, 14, 12, 30),
      );
      final decoded = jsonDecode(contents) as Map<String, dynamic>;
      expect(decoded['format'], 'java-em-pratica-progress');
      expect(decoded['version'], 1);
      expect(decoded['checksum'], isA<String>());
      final changedTimestamp = Map<String, dynamic>.of(decoded)
        ..['exportedAt'] = DateTime.utc(2025).toIso8601String();
      expect(
        () => service.previewJson(jsonEncode(changedTimestamp)),
        throwsFormatException,
      );

      final preview = service.previewJson(contents);
      expect(preview.xp, lessons.first.xp);
      expect(preview.completedPhases, 1);
      expect(preview.exportedAt, DateTime.utc(2026, 12, 14, 12, 30));

      final restored = await openStore('restored');
      final restoredService = ProgressBackupService(restored);
      await restoredService.restore(restoredService.previewJson(contents));
      await restoredService.restore(restoredService.previewJson(contents));

      expect(restored.xp, original.xp);
      expect(restored.dailyGoal, 25);
      expect(restored.playground, 'class Main {}');
      expect(restored.draft(lessons[1]), '{"card":1,"guided":true}');
      expect(restored.lives(lessons[1]), 3);
      expect(restored.isComplete(lessons.first.id), isTrue);
      expect(restored.dailyReview, hasLength(4));
      expect(
        (await restored.readBackupData())['userProgress'],
        (await original.readBackupData())['userProgress'],
      );
      expect(
        (await restored.readBackupData())['reviewItems'],
        (await original.readBackupData())['reviewItems'],
      );

      await original.close();
      await restored.close();
    },
  );

  test(
    'rejects checksum and catalog errors before changing the database',
    () async {
      final source = await openStore('source');
      await source.complete(lessons.first);
      final service = ProgressBackupService(source);
      final valid = await service.exportJson();
      final decoded = jsonDecode(valid) as Map<String, dynamic>;
      (decoded['data'] as Map<String, dynamic>)['userState']['xp'] = 999;

      final destination = await openStore('destination');
      final destinationService = ProgressBackupService(destination);
      expect(
        () => destinationService.previewJson(jsonEncode(decoded)),
        throwsFormatException,
      );
      expect(destination.xp, 0);
      expect(destination.isComplete(lessons.first.id), isFalse);

      await source.close();
      await destination.close();
    },
  );

  test(
    'backup preserves placement waivers independently of completion',
    () async {
      final original = await openStore('placement-source');
      addTearDown(original.close);
      await original.passPlacement('fundamentos');
      final exported = await ProgressBackupService(original).exportJson();

      final restored = await openStore('placement-target');
      addTearDown(restored.close);
      final service = ProgressBackupService(restored);
      await service.restore(service.previewJson(exported));

      expect(restored.placedWorlds, ['fundamentos']);
      expect(restored.isPlacementWaived('pilhas-lifo'), isTrue);
      expect(restored.isComplete('pilhas-lifo'), isFalse);
    },
  );

  test('backup round trips project code and trophy without XP', () async {
    final original = await openStore('project-source');
    addTearDown(original.close);
    await original.complete(lessons[0]);
    await original.complete(lessons[1]);
    final xp = original.xp;
    await original.saveProjectCode('ed1', 'class Main {}');
    await original.completeProject('ed1');
    final backup = await ProgressBackupService(original).exportJson();

    final restored = await openStore('project-target');
    addTearDown(restored.close);
    final service = ProgressBackupService(restored);
    await service.restore(service.previewJson(backup));
    expect(restored.projectCode('ed1'), 'class Main {}');
    expect(restored.isProjectComplete('ed1'), isTrue);
    expect(restored.xp, xp);
  });

  test('QA-07 reverte toda a importação se uma gravação falhar', () async {
    final source = await openStore('source');
    addTearDown(source.close);
    await source.complete(lessons.first);
    await source.recordReviewAttempt(
      lessons.first,
      lessons.first.exercises.first,
      correct: false,
    );
    final backup = await ProgressBackupService(source).exportJson();

    final target = await openStore('target');
    addTearDown(target.close);
    await target.setDailyGoal(25);
    await target.setPlayground('class MeuRascunho {}');
    final original = await target.readBackupData();

    final db = await databaseFactoryFfi.openDatabase(
      '${directory.path}/target.db',
      options: OpenDatabaseOptions(singleInstance: false),
    );
    await db.execute('''
      CREATE TRIGGER bloquear_importacao
      BEFORE INSERT ON review_items
      BEGIN
        SELECT RAISE(ABORT, 'falha simulada na importação');
      END
    ''');
    await db.close();

    final migration = ProgressBackupService(target);
    await expectLater(
      migration.restore(migration.previewJson(backup)),
      throwsA(isA<DatabaseException>()),
    );
    expect(await target.readBackupData(), original);
    expect(target.xp, 0);
    expect(target.playground, 'class MeuRascunho {}');
  });
}
