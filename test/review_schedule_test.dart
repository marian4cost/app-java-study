import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:java_gamificado/course_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'course_fixture.dart';

int _today() {
  final now = DateTime.now();
  return DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
}

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;

  group('QA-14 e QA-15 · revisão espaçada', () {
    late Directory directory;
    late String path;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('review-qa-');
      path = '${directory.path}/course.db';
    });

    tearDown(() async {
      await directory.delete(recursive: true);
    });

    test(
      'prioriza erros com mais falhas e limita a revisão a cinco questões',
      () async {
        final first = loadLesson('curriculum/1-1.json');
        final second = loadLesson('curriculum/1-2.json');
        final store = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: [first, second],
        );

        final errors = [
          for (final lesson in [first, second])
            for (final exercise in lesson.exercises.take(3))
              (lesson: lesson, exercise: exercise),
        ];
        for (var attempt = 0; attempt < 3; attempt++) {
          await store.recordReviewAttempt(
            errors.first.lesson,
            errors.first.exercise,
            correct: false,
          );
        }
        for (final error in errors.skip(1)) {
          await store.recordReviewAttempt(
            error.lesson,
            error.exercise,
            correct: false,
          );
        }
        await store.close();

        final db = await factory.openDatabase(
          path,
          options: OpenDatabaseOptions(singleInstance: false),
        );
        await db.update('review_items', {'due_day': _today()});
        await db.close();

        final reopened = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: [first, second],
        );
        addTearDown(reopened.close);

        expect(reopened.dailyReview, hasLength(5));
        expect(
          reopened.dailyReview.first.exercise.data['id'],
          errors.first.exercise.data['id'],
        );
        expect(
          reopened.dailyReview
              .map((item) => '${item.lesson.id}/${item.exercise.data['id']}')
              .toSet(),
          hasLength(5),
        );

        expect(await reopened.completeDailyReview(reopened.dailyReview), 15);
        expect(reopened.dailyReview, isEmpty);
        expect(await reopened.completeDailyReview(reopened.dailyReview), 0);
        expect(reopened.xp, 15);
      },
    );

    test('libera uma nova revisão e ofensiva após a virada do dia', () async {
      final lesson = loadLesson('curriculum/1-1.json');
      final store = await CourseStore.open(
        factory: factory,
        path: path,
        lessons: [lesson],
      );
      final exercise = lesson.exercises.first;
      await store.recordReviewAttempt(lesson, exercise, correct: false);
      final db = await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await db.update('review_items', {'due_day': _today()});
      await db.update('user_state', {
        'day': _today(),
        'streak': 1,
        'daily_review_claim_day': _today(),
        'xp': 15,
      });
      await db.close();

      await store.refreshDailyReview();
      expect(store.dailyReviewClaimed, isTrue);
      expect(store.dailyReview, isEmpty);

      final nextDay = await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await nextDay.update('user_state', {
        'day': _today() - 1,
        'streak': 1,
        'daily_review_claim_day': _today() - 1,
      });
      await nextDay.update('review_items', {'due_day': _today() - 1});
      await nextDay.close();

      await store.refreshDailyReview();
      expect(store.dailyReviewClaimed, isFalse);
      expect(store.dailyReview, hasLength(1));
      expect(await store.completeDailyReview(store.dailyReview), 15);
      expect(store.xp, 30);
      expect(store.streak, 2);
      await store.close();
    });

    test(
      'acertos programam intervalos de 3, 7 e 14 dias após erro inicial',
      () async {
        final lesson = loadLesson('curriculum/1-1.json');
        final store = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: [lesson],
        );
        final exercise = lesson.exercises.first;
        await store.recordReviewAttempt(lesson, exercise, correct: false);
        expect(store.dailyReview, isEmpty);
        await store.close();

        final db = await factory.openDatabase(
          path,
          options: OpenDatabaseOptions(singleInstance: false),
        );
        await db.update('review_items', {'due_day': _today()});
        await db.close();

        final reopened = await CourseStore.open(
          factory: factory,
          path: path,
          lessons: [lesson],
        );
        addTearDown(reopened.close);

        for (final (step, delay) in [(1, 3), (2, 7), (3, 14)]) {
          await reopened.recordReviewAttempt(lesson, exercise, correct: true);
          final rows = await factory.openDatabase(
            path,
            options: OpenDatabaseOptions(singleInstance: false),
          );
          final item = (await rows.query('review_items')).single;
          expect(item['interval_step'], step);
          expect(item['due_day'], _today() + delay);
          await rows.update('review_items', {'due_day': _today()});
          await rows.close();
        }

        await reopened.recordReviewAttempt(lesson, exercise, correct: false);
        final finalDb = await factory.openDatabase(
          path,
          options: OpenDatabaseOptions(singleInstance: false),
        );
        final reset = (await finalDb.query('review_items')).single;
        expect(reset['interval_step'], 0);
        expect(reset['wrong_count'], 1);
        expect(reset['due_day'], _today() + 1);
        await finalDb.close();
      },
    );
  });

  test(
    'a meta diária aceita apenas 10, 15 ou 25 minutos após reabrir',
    () async {
      final directory = await Directory.systemTemp.createTemp('goal-qa-');
      addTearDown(() => directory.delete(recursive: true));
      final lesson = loadLesson('curriculum/1-1.json');

      for (final minutes in [10, 15, 25]) {
        final path = '${directory.path}/goal-$minutes.db';
        final store = await CourseStore.open(
          factory: databaseFactoryFfi,
          path: path,
          lessons: [lesson],
        );
        await store.setDailyGoal(minutes);
        expect(store.dailyGoal, minutes);
        await store.close();

        final reopened = await CourseStore.open(
          factory: databaseFactoryFfi,
          path: path,
          lessons: [lesson],
        );
        expect(reopened.dailyGoal, minutes);
        await reopened.close();
      }
    },
  );
}
