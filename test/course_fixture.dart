import 'dart:io';

import 'package:java_gamificado/course_store.dart';
import 'package:java_gamificado/lesson_content.dart';

LessonContent loadLesson(String path) =>
    LessonContent.parse(File(path).readAsStringSync());

class CourseFixture implements CourseStore {
  CourseFixture(this.lessons);

  @override
  final List<LessonContent> lessons;

  @override
  Future<Map<String, Object?>> readBackupData() async =>
      throw UnimplementedError();

  @override
  Future<void> restoreBackupData(Map<String, dynamic> data) async =>
      throw UnimplementedError();

  final _completed = <String>{};
  final _projectCodes = <String, String>{};
  final _completedProjects = <String>{};
  final _draft = <String, String?>{};
  final _lives = <String, int>{};
  final _reviewItems = <String, ReviewItem>{};
  bool _reviewClaimed = false;
  bool _playgroundEdited = false;

  @override
  int xp = 0;

  @override
  int streak = 0;

  @override
  int dailyGoal = 10;

  @override
  String playground = '';

  @override
  bool get hasPlaygroundDraft => _playgroundEdited || playground.isNotEmpty;

  @override
  List<ReviewItem> get dailyReview =>
      _reviewClaimed ? const [] : _reviewItems.values.take(5).toList();

  @override
  bool get dailyReviewClaimed => _reviewClaimed;

  @override
  Future<void> refreshDailyReview() async {}

  @override
  int get completedPhases => _completed.length;

  final _placedWorlds = <String>{};

  @override
  List<String> get placedWorlds => List.unmodifiable(_placedWorlds);

  @override
  List<String> get legacyAccessWorlds => const [];

  final _proficientWorlds = <String>{};

  @override
  List<String> get proficientWorlds => List.unmodifiable(_proficientWorlds);

  @override
  bool isWorldComplete(String worldId) {
    final world = lessons.where((lesson) => lesson.worldId == worldId);
    return world.isNotEmpty && world.every((lesson) => isComplete(lesson.id));
  }

  @override
  String? projectCode(String worldId) => _projectCodes[worldId];

  @override
  bool isProjectComplete(String worldId) =>
      _completedProjects.contains(worldId);

  @override
  Future<void> saveProjectCode(String worldId, String code) async {
    if (code.runes.length > 32768) throw const FormatException();
    _projectCodes[worldId] = code;
  }

  @override
  Future<void> completeProject(String worldId) async {
    if (!isWorldComplete(worldId)) throw StateError('World is incomplete');
    _completedProjects.add(worldId);
  }

  @override
  Future<void> passProficiency(String worldId) async {
    if (!isWorldComplete(worldId)) throw StateError('World is incomplete');
    _proficientWorlds.add(worldId);
  }

  @override
  bool isComplete(String lessonId) => _completed.contains(lessonId);

  @override
  bool isPlacementWaived(String lessonId) {
    final lesson = lessons.where((item) => item.id == lessonId).firstOrNull;
    if (lesson == null) return false;
    final positions = <String, int>{};
    for (final item in lessons) {
      positions.putIfAbsent(item.worldId, () => positions.length + 1);
    }
    return _placedWorlds.any(
      (target) => positions[lesson.worldId]! < positions[target]!,
    );
  }

  @override
  int get waivedLessons => lessons
      .where((lesson) => isPlacementWaived(lesson.id) && !isComplete(lesson.id))
      .length;

  @override
  List<LessonContent> placementPrerequisites(String targetWorldId) {
    final positions = <String, int>{};
    for (final lesson in lessons) {
      positions.putIfAbsent(lesson.worldId, () => positions.length + 1);
    }
    final target = positions[targetWorldId];
    if (target == null) throw ArgumentError('Unknown world $targetWorldId');
    return List.unmodifiable(
      lessons.where((lesson) {
        return positions[lesson.worldId]! < target &&
            !isComplete(lesson.id) &&
            !isPlacementWaived(lesson.id);
      }),
    );
  }

  @override
  bool isPlacementAvailable(String targetWorldId) =>
      placementPrerequisites(targetWorldId).isNotEmpty;

  @override
  Future<void> passPlacement(String targetWorldId) async {
    if (!isPlacementAvailable(targetWorldId)) {
      throw StateError('No pending prerequisites');
    }
    _placedWorlds.add(targetWorldId);
  }

  @override
  bool isUnlocked(String lessonId) {
    final index = lessons.indexWhere((lesson) => lesson.id == lessonId);
    if (index < 0) return false;
    if (isComplete(lessonId)) return true;
    final firstInWorld = lessons.indexWhere(
      (lesson) => lesson.worldId == lessons[index].worldId,
    );
    final start = isComplete(lessons[firstInWorld].id) ? firstInWorld : 0;
    return lessons
        .getRange(start, index)
        .every(
          (lesson) => isComplete(lesson.id) || isPlacementWaived(lesson.id),
        );
  }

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
  Future<void> setPlayground(String code) async {
    playground = code;
    _playgroundEdited = true;
  }

  @override
  Future<void> recordReviewAttempt(
    LessonContent lesson,
    Exercise exercise, {
    required bool correct,
  }) async {
    final key = '${lesson.id}/${exercise.data['id']}';
    if (correct) {
      _reviewItems.remove(key);
    } else {
      _reviewItems[key] = ReviewItem(lesson: lesson, exercise: exercise);
    }
  }

  @override
  Future<int> completeDailyReview(List<ReviewItem> items) async {
    if (_reviewClaimed) return 0;
    _reviewClaimed = true;
    xp += 15;
    streak = 1;
    final active = lessons
        .where((lesson) => _draft[lesson.id] != null && !isComplete(lesson.id))
        .firstOrNull;
    if (active != null) _lives[active.id] = 5;
    return 15;
  }

  @override
  Future<void> resetProgress() async {
    xp = 0;
    streak = 0;
    _completed.clear();
    _placedWorlds.clear();
    _proficientWorlds.clear();
    _projectCodes.clear();
    _completedProjects.clear();
    _draft.clear();
    _lives.clear();
  }

  @override
  Future<void> refreshState() async {}

  @override
  Future<void> close() async {}
}
