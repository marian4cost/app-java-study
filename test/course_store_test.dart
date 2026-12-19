import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/course_store.dart';
import 'package:java_gamificado/lesson_content.dart';
import 'package:java_gamificado/progress_backup_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'course_fixture.dart';

List<LessonContent> sampleLessons() {
  final source =
      jsonDecode(File('pilhas.json').readAsStringSync())
          as Map<String, dynamic>;
  LessonContent lesson({
    required String id,
    required String worldId,
    required String phaseId,
    required int position,
    required String title,
  }) {
    final data = Map<String, dynamic>.of(source)
      ..['id'] = id
      ..['worldId'] = worldId
      ..['phaseId'] = phaseId
      ..['position'] = position
      ..['title'] = title;
    return LessonContent.parse(jsonEncode(data));
  }

  return [
    lesson(
      id: 'pilhas-lifo',
      worldId: 'ed1',
      phaseId: 'pilhas',
      position: 1,
      title: 'Pilhas',
    ),
    lesson(
      id: 'filas-fifo',
      worldId: 'ed1',
      phaseId: 'filas',
      position: 1,
      title: 'Filas',
    ),
    lesson(
      id: 'intro-java',
      worldId: 'fundamentos',
      phaseId: 'intro',
      position: 1,
      title: 'Introdução',
    ),
  ];
}

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;

  group('CourseStore', () {
    late Directory directory;
    late String path;
    late List<LessonContent> lessons;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('course-store-test-');
      path = '${directory.path}/course.db';
      lessons = sampleLessons();
    });

    tearDown(() async {
      await directory.delete(recursive: true);
    });

    test(
      'project code and completion persist, back up, and reset independently',
      () async {
        final store = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: lessons,
        );

        expect(store.projectCode('ed1'), isNull);
        expect(store.isProjectComplete('ed1'), isFalse);
        await expectLater(store.completeProject('ed1'), throwsStateError);
        await store.saveProjectCode('ed1', 'public class Main {}');
        await expectLater(
          store.saveProjectCode('ed1', List.filled(32769, 'x').join()),
          throwsFormatException,
        );
        await store.complete(lessons[0]);
        await store.complete(lessons[1]);
        await Future.wait([
          store.completeProject('ed1'),
          store.completeProject('ed1'),
        ]);
        expect(store.isProjectComplete('ed1'), isTrue);
        await store.saveProjectCode('ed1', 'class Main { int x = 2; }');
        expect(store.isProjectComplete('ed1'), isTrue);

        final saved = await store.readBackupData();
        expect(saved['projects'], [
          {
            'worldId': 'ed1',
            'code': 'class Main { int x = 2; }',
            'completed': 1,
          },
        ]);
        await store.close();

        final reopened = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: lessons,
        );
        addTearDown(reopened.close);
        expect(reopened.projectCode('ed1'), 'class Main { int x = 2; }');
        expect(reopened.isProjectComplete('ed1'), isTrue);
        await reopened.resetProgress();
        expect(reopened.projectCode('ed1'), isNull);
        expect(reopened.isProjectComplete('ed1'), isFalse);
      },
    );

    test('restores legacy backup data without project fields', () async {
      final source = await CourseStore.open(
        factory: factory,
        path: path,
        lessons: lessons,
      );
      addTearDown(source.close);
      final legacyBackup = await source.readBackupData();
      legacyBackup.remove('projects');

      final target = await CourseStore.open(
        factory: factory,
        path: '${directory.path}/legacy.db',
        lessons: lessons,
      );
      addTearDown(target.close);
      await target.restoreBackupData(legacyBackup);
      expect(target.projectCode('ed1'), isNull);
      expect(target.isProjectComplete('ed1'), isFalse);
    });

    test('adds project storage when upgrading SQLite v6', () async {
      final store = await CourseStore.open(
        factory: factory,
        path: path,
        lessons: lessons,
      );
      await store.complete(lessons.first);
      final savedXp = store.xp;
      await store.close();

      final v6 = await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await v6.execute('DROP TABLE projects');
      await v6.setVersion(6);
      await v6.close();

      final upgraded = await CourseStore.open(
        factory: factory,
        path: path,
        lessons: lessons,
      );
      addTearDown(upgraded.close);
      expect(upgraded.xp, savedXp);
      expect(upgraded.isComplete(lessons.first.id), isTrue);
      expect(upgraded.projectCode('ed1'), isNull);
      expect(upgraded.isProjectComplete('ed1'), isFalse);
    });

    test(
      'legacy Pilhas completion unlocks Filas with earlier worlds pending',
      () async {
        final catalog = [lessons[2], lessons[0], lessons[1]];
        final store = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: catalog,
        );
        addTearDown(store.close);

        expect(store.isUnlocked('pilhas-lifo'), isFalse);
        expect(store.isUnlocked('filas-fifo'), isFalse);

        await store.complete(catalog[1]);

        expect(store.isUnlocked('filas-fifo'), isTrue);
        expect(store.isComplete('intro-java'), isFalse);
        expect(store.isPlacementWaived('intro-java'), isFalse);
        expect(store.completedPhases, 1);
      },
    );

    test(
      'proficiency persists independently and is included in progress backups',
      () async {
        final store = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: lessons,
        );
        addTearDown(store.close);

        await expectLater(store.passProficiency('ed1'), throwsStateError);
        await store.complete(lessons[0]);
        await store.complete(lessons[1]);
        final totalXp = store.xp;
        await store.passProficiency('ed1');
        await store.passProficiency('ed1');

        expect(store.xp, totalXp);
        expect(store.proficientWorlds, ['ed1']);
        expect(store.placedWorlds, isEmpty);
        final backup = await store.readBackupData();
        expect(backup['proficiencyPasses'], ['ed1']);
        await store.resetProgress();
        expect(store.proficientWorlds, isEmpty);
        await store.restoreBackupData(backup);
        expect(store.proficientWorlds, ['ed1']);
        expect(store.xp, totalXp);
      },
    );

    test('placement bypasses prerequisites without completion or XP', () async {
      LessonContent inWorld(String world, String id, String phase, int pos) {
        final data = Map<String, dynamic>.of(lessons.first.data)
          ..['worldId'] = world
          ..['id'] = id
          ..['phaseId'] = phase
          ..['position'] = pos;
        return LessonContent.parse(jsonEncode(data));
      }

      final catalog = [
        inWorld('fundamentos', 'fundamentos-a', 'f-1', 1),
        inWorld('fundamentos', 'fundamentos-b', 'f-2', 1),
        inWorld('controle', 'controle-a', 'c-1', 1),
        inWorld('poo', 'poo-a', 'p-1', 1),
        inWorld('estaticas', 'estaticas-a', 'e-1', 1),
      ];
      final store = await CourseStore.open(
        factory: factory,
        path: path,
        lessons: catalog,
      );
      addTearDown(store.close);

      await store.complete(catalog.first);
      final xpBeforePlacement = store.xp;
      expect(store.placementPrerequisites('poo').map((l) => l.id), [
        'fundamentos-b',
        'controle-a',
      ]);
      expect(store.isPlacementAvailable('poo'), isTrue);
      await store.passPlacement('poo');
      await store.passPlacement('poo');

      expect(store.xp, xpBeforePlacement);
      expect(store.isComplete('fundamentos-b'), isFalse);
      expect(store.isComplete('controle-a'), isFalse);
      expect(store.isPlacementWaived('fundamentos-b'), isTrue);
      expect(store.isPlacementWaived('controle-a'), isTrue);
      expect(store.isPlacementWaived('poo-a'), isFalse);
      expect(store.isUnlocked('poo-a'), isTrue);
      expect(store.isUnlocked('estaticas-a'), isFalse);
      expect(
        store.placementPrerequisites('estaticas').map((lesson) => lesson.id),
        ['poo-a'],
      );

      final backup = await store.readBackupData();
      expect(backup['placementPasses'], ['poo']);
      await store.resetProgress();
      expect(store.placedWorlds, isEmpty);
    });

    test(
      'upgrades SQLite v3 without losing progress, draft, lives, or review',
      () async {
        final store = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: lessons,
        );
        await store.complete(lessons.first);
        await store.saveDraft(lessons[1], '{"step":2}', lives: 3);
        await store.recordReviewAttempt(
          lessons.first,
          lessons.first.exercises.first,
          correct: false,
        );
        final xpBeforeUpgrade = store.xp;
        await store.close();

        // Android ships schema v3, which has review_items but no placement table.
        final v3 = await factory.openDatabase(
          path,
          options: OpenDatabaseOptions(singleInstance: false),
        );
        await v3.execute('DROP TABLE placement_passes');
        await v3.setVersion(3);
        await v3.close();

        final upgraded = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: lessons,
        );
        addTearDown(upgraded.close);
        expect(upgraded.xp, xpBeforeUpgrade);
        expect(upgraded.isComplete(lessons.first.id), isTrue);
        expect(upgraded.draft(lessons[1]), '{"step":2}');
        expect(upgraded.lives(lessons[1]), 3);
        expect((await upgraded.readBackupData())['reviewItems'], isNotEmpty);
        expect(upgraded.placedWorlds, isEmpty);
        expect(upgraded.isUnlocked(lessons[1].id), isTrue);
      },
    );

    test(
      'o seed libera Pilhas após 4.3 e mantém as quatro fases ED1 em ordem',
      () async {
        final paths = [
          for (var world = 1; world <= 4; world++)
            for (var phase = 1; phase <= 3; phase++)
              'curriculum/$world-$phase.json',
          'pilhas.json',
          'curriculum/5-2.json',
          'curriculum/5-3.json',
          'curriculum/5-4.json',
        ];
        final catalog = paths.map(loadLesson).toList();
        final store = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: catalog,
        );
        addTearDown(store.close);
        expect(
          store.lessons.map((lesson) => lesson.id),
          orderedEquals(catalog.map((lesson) => lesson.id)),
        );
        expect(
          store.lessons
              .skip(6)
              .take(6)
              .map((lesson) => lesson.exercises.last.type),
          orderedEquals([
            ExerciseType.variables,
            ExerciseType.variables,
            ExerciseType.references,
            ExerciseType.array,
            ExerciseType.variables,
            ExerciseType.array,
          ]),
        );
        for (var i = 0; i < catalog.length - 1; i++) {
          final current = catalog[i];
          final next = catalog[i + 1];
          expect(store.isUnlocked(current.id), isTrue, reason: paths[i]);
          expect(store.isUnlocked(next.id), isFalse, reason: paths[i + 1]);
          expect(await store.complete(current), current.xp);
          expect(store.isUnlocked(next.id), isTrue, reason: paths[i + 1]);
        }
        expect(await store.complete(catalog.last), catalog.last.xp);
        expect(store.completedPhases, 16);
      },
    );

    test(
      'atualiza o catálogo preservando 50 XP e libera 1.3 e 2.1 em ordem',
      () async {
        final anatomy = loadLesson('curriculum/1-1.json');
        final variables = loadLesson('curriculum/1-2.json');
        final operators = loadLesson('curriculum/1-3.json');
        final conditionals = loadLesson('curriculum/2-1.json');
        final pilot = loadLesson('pilhas.json');
        final catalog = [anatomy, variables, operators, conditionals, pilot];
        final previousVariables = LessonContent.parse(
          jsonEncode({
            ...variables.data,
            'revision': variables.revision - 1,
            'title': 'Variáveis · revisão anterior',
          }),
        );
        final yesterday = DateTime.now().subtract(const Duration(days: 1));
        final day =
            DateTime.utc(
              yesterday.year,
              yesterday.month,
              yesterday.day,
            ).millisecondsSinceEpoch ~/
            Duration.millisecondsPerDay;
        final legacy = jsonEncode({'xp': 25, 'day': day, 'streak': 1});
        final old = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: [anatomy, previousVariables, operators, conditionals, pilot],
          legacyProgress: legacy,
        );
        await old.complete(anatomy);
        await old.setDailyGoal(25);
        const attempt = '{"position":3,"lives":2}';
        await old.saveDraft(previousVariables, attempt, lives: 2);
        await old.close();
        final versionOne = await factory.openDatabase(path);
        await versionOne.execute(
          'ALTER TABLE user_progress DROP COLUMN draft_payload',
        );
        await versionOne.execute(
          'ALTER TABLE user_progress DROP COLUMN draft_saved_at',
        );
        await versionOne.execute(
          'ALTER TABLE user_state DROP COLUMN daily_review_claim_day',
        );
        await versionOne.execute(
          'ALTER TABLE user_state DROP COLUMN playground_edited',
        );
        await versionOne.execute('DROP TABLE review_items');
        await versionOne.setVersion(1);
        await versionOne.close();

        final updated = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: catalog,
          legacyProgress: legacy,
        );
        addTearDown(updated.close);
        expect(updated.xp, 50);
        expect(updated.isComplete(pilot.id), isTrue);
        expect(updated.dailyGoal, 25);
        expect(updated.lessons[1].title, variables.title);
        expect(
          updated.lessonForAttempt(variables).revision,
          previousVariables.revision,
        );
        expect(updated.draft(variables), attempt);
        expect(updated.lives(variables), 2);
        expect(updated.isUnlocked(variables.id), isTrue);
        expect(updated.isUnlocked(operators.id), isFalse);
        expect(updated.isUnlocked(conditionals.id), isFalse);

        await updated.complete(updated.lessonForAttempt(variables));
        expect(
          updated.lessonForAttempt(variables).revision,
          variables.revision,
        );
        expect(updated.isUnlocked(operators.id), isTrue);
        expect(updated.isUnlocked(conditionals.id), isFalse);
        await updated.complete(operators);
        expect(updated.isUnlocked(conditionals.id), isTrue);
        expect(updated.completedPhases, 4);
        expect(updated.xp, 100);
      },
    );

    test(
      'migra 16 fases sem perder acesso nem prova histórica no backup',
      () async {
        final oldPaths = [
          for (var world = 1; world <= 4; world++)
            for (var phase = 1; phase <= 3; phase++)
              'curriculum/$world-$phase.json',
          'pilhas.json',
          'curriculum/5-2.json',
          'curriculum/5-3.json',
          'curriculum/5-4.json',
        ];
        final newPaths = [
          for (var world = 1; world <= 4; world++)
            for (var phase = 1; phase <= 5; phase++)
              'curriculum/$world-$phase.json',
          'pilhas.json',
          for (var phase = 2; phase <= 6; phase++) 'curriculum/5-$phase.json',
        ];
        final oldCatalog = oldPaths.map(loadLesson).toList();
        final newCatalog = newPaths.map(loadLesson).toList();
        final old = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: oldCatalog,
        );
        for (final lesson in oldCatalog.take(3)) {
          await old.complete(lesson);
        }
        await old.passProficiency('fundamentos');
        final xp = old.xp;
        await old.close();

        final updated = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: newCatalog,
        );
        addTearDown(updated.close);
        expect(updated.xp, xp);
        expect(updated.isUnlocked(newCatalog[3].id), isTrue);
        expect(updated.isUnlocked(newCatalog[5].id), isTrue);
        expect(updated.isUnlocked(newCatalog[6].id), isFalse);
        expect(updated.proficientWorlds, ['fundamentos']);

        final backup = await ProgressBackupService(updated).exportJson();
        final restored = await CourseStore.open(
          factory: factory,
          path: '${directory.path}/restored.db',
          lessons: newCatalog,
        );
        addTearDown(restored.close);
        final service = ProgressBackupService(restored);
        await service.restore(service.previewJson(backup));
        expect(restored.proficientWorlds, ['fundamentos']);
        expect(restored.isUnlocked(newCatalog[5].id), isTrue);
        expect(restored.isUnlocked(newCatalog[6].id), isFalse);
        expect(restored.xp, xp);
      },
    );

    test(
      'reset explícito preserva meta e Playground e impede reimportar XP',
      () async {
        const legacy = '{"xp":25,"day":100,"streak":1}';
        final store = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: lessons,
          legacyProgress: legacy,
        );
        await store.setDailyGoal(15);
        await store.setPlayground('class Main {}');
        await store.saveDraft(lessons.first, '{"lives":2}', lives: 2);
        await store.resetProgress();
        await store.close();
        final reopened = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: lessons,
          legacyProgress: legacy,
        );
        addTearDown(reopened.close);
        expect(reopened.xp, 0);
        expect(reopened.streak, 0);
        expect(reopened.completedPhases, 0);
        expect(reopened.dailyGoal, 15);
        expect(reopened.playground, 'class Main {}');
        expect(reopened.draft(lessons.first), isNull);
        expect(reopened.lives(lessons.first), 5);
        expect(reopened.isUnlocked(lessons.first.id), isTrue);
        expect(reopened.isUnlocked(lessons[1].id), isFalse);
      },
    );

    test(
      'seeds worlds and preserves catalog order for sequential unlocks',
      () async {
        final store = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: lessons,
        );
        var storeClosed = false;
        addTearDown(() async {
          if (!storeClosed) await store.close();
        });

        expect(store.lessons.map((lesson) => lesson.id), [
          'pilhas-lifo',
          'filas-fifo',
          'intro-java',
        ]);
        expect(store.isComplete('pilhas-lifo'), isFalse);
        expect(store.isUnlocked('pilhas-lifo'), isTrue);
        expect(store.isUnlocked('filas-fifo'), isFalse);
        expect(store.isUnlocked('intro-java'), isFalse);
        expect(store.completedPhases, 0);

        expect(await store.complete(lessons[0]), lessons[0].xp);
        expect(store.xp, lessons[0].xp);
        expect(store.isComplete('pilhas-lifo'), isTrue);
        expect(store.isUnlocked('filas-fifo'), isTrue);
        expect(store.isUnlocked('intro-java'), isFalse);
        expect(store.completedPhases, 1);

        expect(await store.complete(lessons[0]), 0);
        expect(store.xp, lessons[0].xp);

        await store.saveDraft(lessons[0], '{"position":4}', lives: 2);
        await store.close();
        storeClosed = true;
        final priorDay = DateTime.now().subtract(const Duration(days: 1));
        final yesterday =
            DateTime.utc(
              priorDay.year,
              priorDay.month,
              priorDay.day,
            ).millisecondsSinceEpoch ~/
            Duration.millisecondsPerDay;
        final database = await factory.openDatabase(path);
        await database.update('user_state', {'day': yesterday, 'streak': 2});
        await database.close();

        final reopened = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: lessons,
        );
        addTearDown(reopened.close);
        expect(await reopened.complete(lessons[0]), 0);
        expect(reopened.isComplete(lessons[0].id), isTrue);
        expect(reopened.xp, lessons[0].xp);
        expect(reopened.streak, 3);
        expect(reopened.draft(lessons[0]), isNull);
        expect(reopened.lives(lessons[0]), 5);
      },
    );

    test(
      'migrates existing XP, streak, phase completion, and daily goal once',
      () async {
        final legacy = jsonEncode({
          'xp': 75,
          'day':
              DateTime.utc(
                DateTime.now().year,
                DateTime.now().month,
                DateTime.now().day,
              ).millisecondsSinceEpoch ~/
              Duration.millisecondsPerDay,
          'streak': 4,
          'coffees': 3,
        });
        final first = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: lessons,
          legacyProgress: legacy,
          legacyGoal: 15,
          legacyDraft: '{"position":2,"response":["option-b"]}',
        );
        expect(first.xp, 75);
        expect(first.streak, 4);
        expect(first.dailyGoal, 15);
        expect(first.isComplete('pilhas-lifo'), isTrue);
        expect(first.completedPhases, 1);
        expect(first.isUnlocked('filas-fifo'), isTrue);
        expect(jsonDecode(first.draft(lessons.first)!)['lives'], 5);
        expect(jsonDecode(first.draft(lessons.first)!)['response'], [
          'option-b',
        ]);
        await first.setDailyGoal(25);
        await first.close();

        final reopened = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: lessons,
          legacyProgress: jsonEncode({'xp': 999, 'day': null, 'streak': 0}),
          legacyGoal: 10,
          legacyDraft: null,
        );
        addTearDown(reopened.close);
        expect(reopened.xp, 75);
        expect(reopened.streak, 4);
        expect(reopened.dailyGoal, 25);
        expect(reopened.draft(lessons.first), isNotNull);
      },
    );

    test('saves draft and remaining lives in the same SQLite record', () async {
      final store = await CourseStore.open(
        factory: factory,
        path: path,
        lessons: lessons,
      );
      addTearDown(store.close);
      final lesson = lessons.first;

      await store.saveDraft(lesson, '{"position":2}', lives: 3);
      expect(store.draft(lesson), '{"position":2}');
      expect(store.lives(lesson), 3);

      await store.saveDraft(lesson, null, lives: 5);
      expect(store.draft(lesson), isNull);
      expect(store.lives(lesson), 5);
      await expectLater(
        store.saveDraft(lesson, null, lives: 6),
        throwsRangeError,
      );
    });

    test('stores playground code and daily study goal on device', () async {
      final store = await CourseStore.open(
        factory: factory,
        path: path,
        lessons: lessons,
      );
      addTearDown(store.close);

      await store.setDailyGoal(25);
      await store.setPlayground('class Main {}');
      expect(store.dailyGoal, 25);
      expect(store.playground, 'class Main {}');
      expect(store.hasPlaygroundDraft, isTrue);
    });

    test(
      'schedules missed items, awards once daily, and restores latest draft lives',
      () async {
        final store = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: lessons,
        );
        final lesson = lessons.first;
        final exercise = lesson.exercises.first;
        await store.recordReviewAttempt(lesson, exercise, correct: false);
        expect(store.dailyReview, isEmpty);
        await store.saveDraft(lessons[0], '{"position":1}', lives: 1);
        await store.saveDraft(lessons[1], '{"position":2}', lives: 2);
        await store.close();

        final database = await factory.openDatabase(path);
        final now = DateTime.now();
        final today =
            DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/
            Duration.millisecondsPerDay;
        await database.update(
          'review_items',
          {'due_day': today},
          where: 'lesson_id = ? AND exercise_id = ?',
          whereArgs: [lesson.id, exercise.data['id']],
        );
        await database.update(
          'user_progress',
          {'draft_saved_at': 1},
          where: 'lesson_id = ?',
          whereArgs: [lessons[0].id],
        );
        await database.update(
          'user_progress',
          {'draft_saved_at': 2},
          where: 'lesson_id = ?',
          whereArgs: [lessons[1].id],
        );
        await database.close();

        final reopened = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: lessons,
        );
        addTearDown(reopened.close);
        expect(reopened.dailyReview, hasLength(1));
        expect(
          reopened.dailyReview.first.exercise.data['id'],
          exercise.data['id'],
        );

        final earned = await reopened.completeDailyReview(reopened.dailyReview);
        expect(earned, 15);
        expect(reopened.xp, 15);
        expect(reopened.dailyReviewClaimed, isTrue);
        expect(reopened.lives(lessons[0]), 1);
        expect(reopened.lives(lessons[1]), 5);
        expect(await reopened.completeDailyReview(reopened.dailyReview), 0);
        expect(reopened.xp, 15);
        await reopened.resetProgress();
        expect(reopened.dailyReviewClaimed, isFalse);
        expect(reopened.dailyReview, isEmpty);
        expect(reopened.xp, 0);
      },
    );

    test(
      'upgrades v2 without deleting drafts, progress, or saved lesson content',
      () async {
        final older = lessons.first;
        final priorRevision = LessonContent.parse(
          jsonEncode({
            ...older.data,
            'revision': older.revision - 1,
            'title': 'Pilhas · revisão anterior',
            'pocketCard': {
              ...older.pocketCard,
              'title': 'Cartão salvo antes da migração',
            },
          }),
        );
        final oldStore = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: [priorRevision],
        );
        await oldStore.complete(priorRevision);
        await oldStore.saveDraft(priorRevision, '{"position":3}', lives: 2);
        await oldStore.setPlayground('');
        await oldStore.close();

        final changedStore = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: [older],
        );
        await changedStore.close();
        final versionTwo = await factory.openDatabase(path);
        await versionTwo.execute(
          'ALTER TABLE user_progress DROP COLUMN draft_saved_at',
        );
        await versionTwo.execute(
          'ALTER TABLE user_state DROP COLUMN daily_review_claim_day',
        );
        await versionTwo.execute(
          'ALTER TABLE user_state DROP COLUMN playground_edited',
        );
        await versionTwo.execute('DROP TABLE review_items');
        await versionTwo.setVersion(2);
        await versionTwo.close();

        final upgraded = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: [older],
        );
        addTearDown(upgraded.close);
        expect(upgraded.xp, older.xp);
        expect(upgraded.isComplete(older.id), isTrue);
        expect(upgraded.draft(older), '{"position":3}');
        expect(upgraded.lives(older), 2);
        expect(
          upgraded.lessonForAttempt(older).revision,
          priorRevision.revision,
        );
        expect(
          upgraded.lessonForAttempt(older).pocketCard['title'],
          'Cartão salvo antes da migração',
        );
        expect(upgraded.hasPlaygroundDraft, isFalse);
        await upgraded.setPlayground('');
        expect(upgraded.hasPlaygroundDraft, isTrue);
      },
    );
  });
}
