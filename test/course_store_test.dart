import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/course_store.dart';
import 'package:java_gamificado/lesson_content.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
    });
  });
}
