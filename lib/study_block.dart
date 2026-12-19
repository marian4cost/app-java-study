import 'dart:math' as math;

import 'lesson_content.dart';

class StudyBlock {
  const StudyBlock({
    required this.title,
    required this.firstCard,
    required this.endCard,
    required this.firstExercise,
    required this.endExercise,
  });

  final String title;
  final int firstCard;
  final int endCard;
  final int firstExercise;
  final int endExercise;

  int get exercises => endExercise - firstExercise;

  static List<StudyBlock> forLesson(LessonContent lesson) {
    final cards = lesson.cards.length;
    final exercises = lesson.exercises.length;
    final count = math.min(3, math.min(cards, exercises));
    if (count == 0) return const [];
    const titles = ['Começar', 'Consolidar', 'Aplicar'];
    int boundary(int total, int index) => (index * total + count - 1) ~/ count;
    return [
      for (var i = 0; i < count; i++)
        StudyBlock(
          title: titles[i],
          firstCard: boundary(cards, i),
          endCard: boundary(cards, i + 1),
          firstExercise: boundary(exercises, i),
          endExercise: boundary(exercises, i + 1),
        ),
    ];
  }

  static int indexAt(List<StudyBlock> blocks, int position) {
    if (blocks.isEmpty) return 0;
    final index = blocks.indexWhere((block) => position < block.endExercise);
    return index < 0 ? blocks.length - 1 : index;
  }
}
