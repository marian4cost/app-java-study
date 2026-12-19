import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'course_store.dart';
import 'lesson_content.dart';

class ProgressBackupService {
  ProgressBackupService(this.store);

  static const filename = 'java_em_pratica_backup_v1.json';
  static const _format = 'java-em-pratica-progress';
  static const _version = 1;
  static const maxBytes = 4 * 1024 * 1024;

  final CourseStore store;

  Future<String> exportJson({DateTime? now}) async {
    final data = await store.readBackupData();
    final exportedAt = (now ?? DateTime.now().toUtc())
        .toUtc()
        .toIso8601String();
    _validateData(data);
    final checksum = _checksum(_format, _version, exportedAt, data);
    final backup = _envelope(_format, _version, exportedAt, data, checksum);
    final json = const JsonEncoder.withIndent('  ').convert(backup);
    if (utf8.encode(json).length > maxBytes) {
      throw const FormatException('O backup excede o limite de 4 MiB.');
    }
    return json;
  }

  ProgressBackupPreview previewJson(String contents) {
    if (utf8.encode(contents).length > maxBytes) {
      throw const FormatException('O arquivo excede o limite de 4 MiB.');
    }
    final decoded = jsonDecode(contents);
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != _format ||
        decoded['version'] != _version ||
        decoded['exportedAt'] is! String ||
        decoded['checksum'] is! String ||
        decoded['data'] is! Map<String, dynamic>) {
      throw const FormatException('O arquivo não é um backup v1 válido.');
    }
    final exportedAt = DateTime.tryParse(decoded['exportedAt'] as String);
    if (exportedAt == null || !exportedAt.isUtc) {
      throw const FormatException('A data de exportação do backup é inválida.');
    }
    final data = decoded['data'] as Map<String, dynamic>;
    final expected = _checksum(
      decoded['format'] as String,
      decoded['version'] as int,
      decoded['exportedAt'] as String,
      data,
    );
    if (!_constantTimeEquals(decoded['checksum'] as String, expected)) {
      throw const FormatException('O checksum do backup não confere.');
    }
    final state = _validateData(data);
    final rows = data['userProgress'] as List<dynamic>;
    final completedByPhase = <String, bool>{};
    for (final row in rows.cast<Map<String, dynamic>>()) {
      final lesson = store.lessons.firstWhere(
        (item) => item.id == row['lessonId'],
      );
      completedByPhase[lesson.phaseId] =
          (completedByPhase[lesson.phaseId] ?? true) && row['completed'] == 1;
    }
    final lessonsById = {for (final lesson in store.lessons) lesson.id: lesson};
    final reviews = data['reviewItems'] as List<dynamic>;
    final inactiveReviewItems = reviews.where((raw) {
      final review = raw as Map<String, dynamic>;
      final lesson = lessonsById[review['lessonId'] as String]!;
      return review['revision'] != lesson.revision ||
          !lesson.exercises.any(
            (exercise) => exercise.data['id'] == review['exerciseId'],
          );
    }).length;
    return ProgressBackupPreview._(
      data,
      exportedAt,
      state['xp'] as int,
      state['streak'] as int,
      completedByPhase.values.where((complete) => complete).length,
      inactiveReviewItems,
    );
  }

  static Map<String, Object?> _envelope(
    String format,
    int version,
    String exportedAt,
    Map<String, dynamic> data,
    String checksum,
  ) => {
    'format': format,
    'version': version,
    'exportedAt': exportedAt,
    'data': data,
    'checksum': checksum,
  };

  static String _checksum(
    String format,
    int version,
    String exportedAt,
    Map<String, dynamic> data,
  ) => sha256
      .convert(
        utf8.encode(
          jsonEncode(_envelope(format, version, exportedAt, data, '')),
        ),
      )
      .toString();

  Future<void> restore(ProgressBackupPreview preview) async {
    await store.restoreBackupData(preview._data);
  }

  Map<String, dynamic> _validateData(Map<String, dynamic> data) {
    if (!_hasKeys(data, {'userState', 'userProgress', 'reviewItems'})) {
      throw const FormatException('O backup está incompleto.');
    }
    final state = data['userState'];
    final progress = data['userProgress'];
    final reviews = data['reviewItems'];
    final placementPasses = data['placementPasses'] ?? const <dynamic>[];
    final proficiencyPasses = data['proficiencyPasses'] ?? const <dynamic>[];
    final legacyAccessWorlds = data['legacyAccessWorlds'] ?? const <dynamic>[];
    final projects = data['projects'] ?? const <dynamic>[];
    if (state is! Map<String, dynamic> ||
        progress is! List<dynamic> ||
        reviews is! List<dynamic> ||
        placementPasses is! List<dynamic> ||
        proficiencyPasses is! List<dynamic> ||
        legacyAccessWorlds is! List<dynamic> ||
        projects is! List<dynamic> ||
        !_hasKeys(state, {
          'xp',
          'day',
          'streak',
          'dailyGoal',
          'playground',
          'playgroundEdited',
          'dailyReviewClaimDay',
        })) {
      throw const FormatException('Os dados do backup têm formato inválido.');
    }
    _nonNegative(state['xp'], 'XP');
    _nonNegative(state['streak'], 'ofensiva');
    final goal = state['dailyGoal'];
    if (goal is! int || !{10, 15, 25}.contains(goal)) {
      throw const FormatException('A meta diária do backup é inválida.');
    }
    _nullableDay(state['day'], 'dia de estudo');
    _nullableDay(state['dailyReviewClaimDay'], 'data da revisão');
    if (state['playground'] is! String ||
        state['playgroundEdited'] is! int ||
        !{0, 1}.contains(state['playgroundEdited'])) {
      throw const FormatException('O código salvo no backup é inválido.');
    }

    final lessonsById = {for (final lesson in store.lessons) lesson.id: lesson};
    final worldIds = store.lessons.map((lesson) => lesson.worldId).toSet();
    final passedWorlds = <String>{};
    for (final worldId in placementPasses) {
      if (worldId is! String ||
          !worldIds.contains(worldId) ||
          !passedWorlds.add(worldId)) {
        throw const FormatException('O backup contém nivelamentos inválidos.');
      }
    }
    final accessWorlds = <String>{};
    for (final worldId in legacyAccessWorlds) {
      if (worldId is! String ||
          !worldIds.contains(worldId) ||
          !accessWorlds.add(worldId)) {
        throw const FormatException('O backup contém acessos inválidos.');
      }
    }
    final progressIds = <String>{};
    for (final raw in progress) {
      if (raw is! Map<String, dynamic> ||
          !_hasKeys(raw, {
            'lessonId',
            'completed',
            'xpAwarded',
            'draft',
            'draftPayload',
            'draftSavedAt',
            'lives',
          })) {
        throw const FormatException('Uma fase do backup tem formato inválido.');
      }
      final id = raw['lessonId'];
      final lesson = id is String ? lessonsById[id] : null;
      if (lesson == null || !progressIds.add(id as String)) {
        throw const FormatException(
          'O backup contém fases desconhecidas ou repetidas.',
        );
      }
      if (raw['completed'] is! int ||
          !{0, 1}.contains(raw['completed']) ||
          raw['xpAwarded'] is! int ||
          (raw['xpAwarded'] as int) < 0 ||
          raw['lives'] is! int ||
          (raw['lives'] as int) < 0 ||
          (raw['lives'] as int) > 5) {
        throw const FormatException(
          'XP, conclusão ou vidas inválidos no backup.',
        );
      }
      _nullableInteger(raw['draftSavedAt'], 'data do rascunho');
      final draft = raw['draft'];
      final draftPayload = raw['draftPayload'];
      if (draft != null && draft is! String ||
          draftPayload != null && draftPayload is! String ||
          draft is String && utf8.encode(draft).length > 65536) {
        throw const FormatException('O rascunho de uma fase é inválido.');
      }
      var draftLesson = lesson;
      if (draftPayload is String) {
        try {
          final payload = jsonDecode(draftPayload);
          if (payload is! Map<String, dynamic> || payload['id'] != id) {
            throw const FormatException('Lição inválida');
          }
          final savedLesson = LessonContent.parse(draftPayload);
          if (savedLesson.worldId != lesson.worldId ||
              savedLesson.phaseId != lesson.phaseId ||
              savedLesson.position != lesson.position ||
              savedLesson.revision < 1 ||
              savedLesson.revision > lesson.revision ||
              savedLesson.cards.isEmpty ||
              savedLesson.exercises.isEmpty) {
            throw const FormatException('Revisão incompatível');
          }
          final savedExerciseIds = <String>{};
          for (final exercise in savedLesson.exercises) {
            final exerciseId = exercise.data['id'];
            if (exerciseId is! String || !savedExerciseIds.add(exerciseId)) {
              throw const FormatException('Questões duplicadas');
            }
          }
          draftLesson = savedLesson;
        } on Object {
          throw const FormatException(
            'O conteúdo de uma fase salva é inválido.',
          );
        }
      }
      if (draft is String) _validateDraft(draft, draftLesson);
    }
    final legacyIds = _legacyCatalogIds();
    final historicalProofIds = legacyIds.length == 16
        ? legacyIds
        : lessonsById.keys.toSet();
    final isLegacyCatalog =
        legacyIds.length == 16 &&
        progressIds.length == 16 &&
        progressIds.containsAll(legacyIds) &&
        legacyIds.containsAll(progressIds);
    if (progressIds.length != lessonsById.length && !isLegacyCatalog) {
      throw const FormatException(
        'O catálogo do backup não corresponde a este app.',
      );
    }

    final completedLessons = {
      for (final row in progress.cast<Map<String, dynamic>>())
        if (row['completed'] == 1) row['lessonId'],
    };
    final projectWorlds = <String>{};
    for (final raw in projects) {
      if (raw is! Map<String, dynamic> ||
          !_hasKeys(raw, {'worldId', 'code', 'completed'})) {
        throw const FormatException(
          'Um projeto do backup tem formato inválido.',
        );
      }
      final worldId = raw['worldId'];
      final code = raw['code'];
      final completed = raw['completed'];
      if (worldId is! String ||
          !worldIds.contains(worldId) ||
          !projectWorlds.add(worldId) ||
          code is! String ||
          code.runes.length > 32768 ||
          completed is! int ||
          !{0, 1}.contains(completed)) {
        throw const FormatException('O backup contém projetos inválidos.');
      }
      if (completed == 1 &&
          store.lessons.any(
            (lesson) =>
                lesson.worldId == worldId &&
                !completedLessons.contains(lesson.id),
          )) {
        throw const FormatException('O backup conclui um projeto incompleto.');
      }
    }
    final provedWorlds = <String>{};
    for (final worldId in proficiencyPasses) {
      if (worldId is! String ||
          !worldIds.contains(worldId) ||
          !provedWorlds.add(worldId) ||
          store.lessons.any(
            (lesson) =>
                lesson.worldId == worldId &&
                historicalProofIds.contains(lesson.id) &&
                !completedLessons.contains(lesson.id),
          )) {
        throw const FormatException('O backup contém provas finais inválidas.');
      }
    }

    final reviewKeys = <String>{};
    for (final raw in reviews) {
      if (raw is! Map<String, dynamic> ||
          !_hasKeys(raw, {
            'lessonId',
            'exerciseId',
            'revision',
            'dueDay',
            'intervalStep',
            'wrongCount',
            'lastAttemptDay',
          })) {
        throw const FormatException(
          'Uma questão de revisão tem formato inválido.',
        );
      }
      final lessonId = raw['lessonId'];
      final exerciseId = raw['exerciseId'];
      if (lessonId is! String ||
          exerciseId is! String ||
          !lessonsById.containsKey(lessonId) ||
          exerciseId.isEmpty ||
          !reviewKeys.add('$lessonId/$exerciseId')) {
        throw const FormatException(
          'O backup contém questões desconhecidas ou repetidas.',
        );
      }
      final lesson = lessonsById[lessonId]!;
      if (raw['revision'] is! int ||
          (raw['revision'] as int) < 1 ||
          (raw['revision'] as int) > lesson.revision ||
          raw['intervalStep'] is! int ||
          (raw['intervalStep'] as int) < 0 ||
          (raw['intervalStep'] as int) > 3 ||
          raw['wrongCount'] is! int ||
          (raw['wrongCount'] as int) < 0) {
        throw const FormatException('O agendamento de uma questão é inválido.');
      }
      _nonNegative(raw['dueDay'], 'data da questão');
      _nonNegative(raw['lastAttemptDay'], 'data da questão');
    }
    return state;
  }

  Set<String> _legacyCatalogIds() {
    final ids = <String>{};
    final worldIds = store.lessons.map((lesson) => lesson.worldId).toSet();
    for (final worldId in worldIds) {
      final worldLessons = store.lessons
          .where((lesson) => lesson.worldId == worldId)
          .toList();
      final phases = worldLessons
          .map((lesson) => lesson.phaseId)
          .toSet()
          .toList();
      for (final lesson in worldLessons) {
        if (phases.indexOf(lesson.phaseId) < phases.length - 2) {
          ids.add(lesson.id);
        }
      }
    }
    return ids;
  }

  static void _validateDraft(String encoded, LessonContent lesson) {
    final draft = jsonDecode(encoded);
    if (draft is! Map<String, dynamic>) {
      throw const FormatException('O rascunho não é um objeto JSON.');
    }
    final card = draft['card'] ?? 0;
    final position = draft['position'] ?? 0;
    final frame = draft['frameIndex'] ?? 0;
    final missed = draft['missed'] ?? const <Object>[];
    final practicing = draft['practicing'] ?? false;
    final guided = draft['guided'];
    final correct = draft['correct'];
    final count = lesson.exercises.length;
    if (card is! int ||
        card < 0 ||
        card >= lesson.cards.length ||
        frame is! int ||
        frame < 0 ||
        position is! int ||
        position < 0 ||
        position > count ||
        missed is! List ||
        missed.any((index) => index is! int || index < 0 || index >= count) ||
        practicing is! bool ||
        (guided != null && guided is! bool) ||
        (correct != null && correct is! bool) ||
        (position == count && missed.isEmpty && practicing)) {
      throw const FormatException('O rascunho contém uma etapa inválida.');
    }
    final response = draft['response'];
    if (!practicing || response == null) return;
    final exercise =
        lesson.exercises[position == count ? missed.first as int : position];
    final candidate = switch (exercise.type) {
      ExerciseType.trace || ExerciseType.spotError => response is String,
      ExerciseType.fillBlank =>
        response is Map && response.values.every((value) => value is String),
      ExerciseType.array =>
        response is List &&
            response.every(
              (step) => step is List && step.every((index) => index is int),
            ),
      _ => response is List && response.every((item) => item is String),
    };
    if (!candidate) {
      throw const FormatException('A resposta do rascunho é incompatível.');
    }
  }

  static bool _hasKeys(Map<String, dynamic> map, Set<String> keys) =>
      map.keys.toSet().containsAll(keys);

  static int _nonNegative(Object? value, String field) {
    if (value is! int || value < 0) {
      throw FormatException('O campo $field do backup é inválido.');
    }
    return value;
  }

  static int? _nullableDay(Object? value, String field) =>
      value == null ? null : _nonNegative(value, field);

  static int? _nullableInteger(Object? value, String field) =>
      value == null || value is int
      ? value as int?
      : throw FormatException('O campo $field do backup é inválido.');

  static bool _constantTimeEquals(String supplied, String expected) {
    if (supplied.length != expected.length) return false;
    var difference = 0;
    for (var index = 0; index < supplied.length; index++) {
      difference |= supplied.codeUnitAt(index) ^ expected.codeUnitAt(index);
    }
    return difference == 0;
  }
}

class ProgressBackupPreview {
  const ProgressBackupPreview._(
    this._data,
    this.exportedAt,
    this.xp,
    this.streak,
    this.completedPhases,
    this.inactiveReviewItems,
  );

  final Map<String, dynamic> _data;
  final DateTime exportedAt;
  final int xp;
  final int streak;
  final int completedPhases;
  final int inactiveReviewItems;
}
