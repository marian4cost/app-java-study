import 'dart:io';

import 'package:java_gamificado/course_store.dart';
import 'package:java_gamificado/lesson_content.dart';

LessonContent loadLesson(String path) =>
    LessonContent.parse(File(path).readAsStringSync());

class CourseFixture implements CourseStore {
  CourseFixture(this.lessons);

  @override
  final List<LessonContent> lessons;

  final _completed = <String>{};
  final _draft = <String, String?>{};
  final _lives = <String, int>{};

  @override
  int xp = 0;

  @override
  int streak = 0;

  @override
  int dailyGoal = 10;

  @override
  String playground = '';

  @override
  int get completedPhases => _completed.length;

  @override
  bool isComplete(String lessonId) => _completed.contains(lessonId);

  @override
  bool isUnlocked(String lessonId) =>
      isComplete(lessonId) ||
      lessons.where((lesson) => !isComplete(lesson.id)).firstOrNull?.id ==
          lessonId;

  @override
  String? draft(LessonContent lesson) => _draft[lesson.id];

  @override
  LessonContent lessonForAttempt(LessonContent lesson) => lesson;

  @override
  int? lives(LessonContent lesson) => _lives[lesson.id];

  @override
  Future<void> saveDraft(
    LessonContent lesson,
    String? draft, {
    required int lives,
  }) async {
    _draft[lesson.id] = draft;
    _lives[lesson.id] = lives;
  }

  @override
  Future<int> complete(LessonContent lesson) async {
    final earned = _completed.add(lesson.id) ? lesson.xp : 0;
    xp += earned;
    streak = 1;
    await saveDraft(lesson, null, lives: 5);
    return earned;
  }

  @override
  Future<void> setDailyGoal(int value) async => dailyGoal = value;

  @override
  Future<void> setPlayground(String code) async => playground = code;

  @override
  Future<void> resetProgress() async {
    xp = 0;
    streak = 0;
    _completed.clear();
    _draft.clear();
    _lives.clear();
  }

  @override
  Future<void> refreshState() async {}

  @override
  Future<void> close() async {}
}
