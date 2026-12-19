import 'dart:convert';
import 'dart:math' as math;

import 'package:sqflite/sqflite.dart';

import 'lesson_content.dart';

class CourseStore {
  CourseStore._(this._database);

  final Database _database;
  late final List<LessonContent> _lessons;
  List<LessonContent> get lessons => _lessons;

  static const _schemaVersion = 7;
  static const _stateId = 1;

  static Future<CourseStore> open({
    required DatabaseFactory factory,
    required String path,
    required List<LessonContent> lessons,
    String? legacyProgress,
    int? legacyGoal,
    String? legacyDraft,
  }) async {
    final orderedLessons = List<LessonContent>.of(lessons);
    _validateCatalog(orderedLessons);

    final database = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _schemaVersion,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) => _createSchema(db),
        onUpgrade: (db, oldVersion, _) async {
          if (oldVersion < 2) {
            await db.execute(
              'ALTER TABLE user_progress ADD COLUMN draft_payload TEXT',
            );
          }
          if (oldVersion < 3) {
            await _upgradeToThree(db);
          }
          if (oldVersion < 4) {
            await _createPlacementTable(db);
          }
          if (oldVersion < 5) {
            await _createProficiencyTable(db);
          }
          if (oldVersion < 6) await _createLegacyAccessTable(db);
          if (oldVersion < 7) await _createProjectsTable(db);
        },
      ),
    );
    final store = CourseStore._(database);
    try {
      final previouslySeededWorlds = await database.query(
        'worlds',
        columns: ['id'],
        orderBy: 'position',
      );
      final previousCatalog = previouslySeededWorlds.isEmpty
          ? <Map<String, Object?>>[]
          : await database.rawQuery('''
              SELECT lessons.id, phases.world_id
              FROM lessons
              JOIN phases ON phases.id = lessons.phase_id
              JOIN worlds ON worlds.id = phases.world_id
              ORDER BY worlds.position, phases.position, lessons.position
            ''');
      final previousCompletions = (await database.query(
        'user_progress',
        columns: ['lesson_id'],
        where: 'completed = 1',
      )).map((row) => row['lesson_id'] as String).toSet();
      await store._seedCatalog(orderedLessons);
      if (previousCatalog.isNotEmpty) {
        final currentFirstWorld = orderedLessons.first.worldId;
        final candidateWorlds = <String>{
          previouslySeededWorlds.first['id'] as String,
        };
        final priorLessonIds = <String>[];
        var previousWorldId = previousCatalog.first['world_id'] as String;
        for (final row in previousCatalog) {
          final worldId = row['world_id'] as String;
          if (worldId != previousWorldId) {
            if (priorLessonIds.every(previousCompletions.contains)) {
              candidateWorlds.add(worldId);
            }
            previousWorldId = worldId;
          }
          priorLessonIds.add(row['id'] as String);
        }
        for (final worldId in candidateWorlds) {
          if (worldId != currentFirstWorld &&
              orderedLessons.any((lesson) => lesson.worldId == worldId)) {
            await database.insert(
              'legacy_access',
              {'world_id': worldId},
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        }
      }
      final catalog = await database.rawQuery('''
        SELECT lessons.id, lessons.payload FROM lessons
        JOIN phases ON phases.id = lessons.phase_id
        JOIN worlds ON worlds.id = phases.world_id
        ORDER BY worlds.position, phases.position, lessons.position
      ''');
      final published = orderedLessons.map((lesson) => lesson.id).toSet();
      store._lessons = List.unmodifiable(
        catalog
            .where((row) => published.contains(row['id']))
            .map((row) => LessonContent.parse(row['payload'] as String)),
      );
      await store._migrateLegacy(legacyProgress, legacyGoal, legacyDraft);
      await store.refreshState();
      await store._refreshProgress();
      await store._refreshPlacementPasses();
      await store._refreshReviewItems();
      await store._refreshProjects();
      return store;
    } catch (_) {
      await database.close();
      rethrow;
    }
  }

  static void _validateCatalog(List<LessonContent> lessons) {
    final lessonIds = <String>{};
    final positions = <String>{};
    for (final lesson in lessons) {
      if (!lessonIds.add(lesson.id)) {
        throw ArgumentError('Lição duplicada no catálogo: ${lesson.id}');
      }
      final key = '${lesson.worldId}/${lesson.phaseId}/${lesson.position}';
      if (!positions.add(key)) {
        throw ArgumentError('Posição duplicada no catálogo: $key');
      }
    }
  }

  static Future<void> _createSchema(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE worlds (
        id TEXT PRIMARY KEY,
        position INTEGER NOT NULL UNIQUE,
        title TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE phases (
        id TEXT PRIMARY KEY,
        world_id TEXT NOT NULL REFERENCES worlds(id),
        position INTEGER NOT NULL,
        title TEXT NOT NULL,
        UNIQUE (world_id, position)
      )
    ''');
    await db.execute('''
      CREATE TABLE lessons (
        id TEXT PRIMARY KEY,
        phase_id TEXT NOT NULL REFERENCES phases(id),
        position INTEGER NOT NULL,
        title TEXT NOT NULL,
        payload TEXT NOT NULL,
        UNIQUE (phase_id, position)
      )
    ''');
    await db.execute('''
      CREATE TABLE user_progress (
        lesson_id TEXT PRIMARY KEY REFERENCES lessons(id),
        completed INTEGER NOT NULL DEFAULT 0 CHECK (completed IN (0, 1)),
        xp_awarded INTEGER NOT NULL DEFAULT 0,
        draft TEXT,
        draft_payload TEXT,
        draft_saved_at INTEGER,
        lives INTEGER NOT NULL DEFAULT 5 CHECK (lives BETWEEN 0 AND 5)
      )
    ''');
    await db.execute('''
      CREATE TABLE user_state (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        xp INTEGER NOT NULL DEFAULT 0,
        day INTEGER,
        streak INTEGER NOT NULL DEFAULT 0,
        daily_goal INTEGER NOT NULL DEFAULT 10,
        playground TEXT NOT NULL DEFAULT '',
        legacy_migrated INTEGER NOT NULL DEFAULT 0,
        daily_review_claim_day INTEGER,
        playground_edited INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await _createReviewTable(db);
    await _createPlacementTable(db);
    await _createProficiencyTable(db);
    await _createLegacyAccessTable(db);
    await _createProjectsTable(db);
    await db.insert('user_state', {'id': _stateId});
  }

  static Future<void> _createPlacementTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS placement_passes (
        target_world_id TEXT PRIMARY KEY REFERENCES worlds(id)
      )
    ''');
  }

  static Future<void> _createProficiencyTable(DatabaseExecutor db) =>
      db.execute('''
      CREATE TABLE IF NOT EXISTS proficiency_passes (
        world_id TEXT PRIMARY KEY REFERENCES worlds(id)
      )
    ''');

  static Future<void> _createLegacyAccessTable(DatabaseExecutor db) =>
      db.execute('''
      CREATE TABLE IF NOT EXISTS legacy_access (
        world_id TEXT PRIMARY KEY REFERENCES worlds(id)
      )
    ''');

  static Future<void> _createProjectsTable(DatabaseExecutor db) =>
      db.execute('''
      CREATE TABLE IF NOT EXISTS projects (
        world_id TEXT PRIMARY KEY REFERENCES worlds(id) ON DELETE CASCADE,
        code TEXT NOT NULL DEFAULT '',
        completed INTEGER NOT NULL DEFAULT 0 CHECK (completed IN (0, 1))
      )
    ''');

  static Future<void> _upgradeToThree(DatabaseExecutor db) async {
    await db.execute(
      'ALTER TABLE user_progress ADD COLUMN draft_saved_at INTEGER',
    );
    await db.execute(
      'ALTER TABLE user_state ADD COLUMN daily_review_claim_day INTEGER',
    );
    await db.execute(
      'ALTER TABLE user_state ADD COLUMN playground_edited INTEGER NOT NULL DEFAULT 0',
    );
    await _createReviewTable(db);
    await db.execute('''
      UPDATE user_progress
      SET draft_saved_at = CAST(strftime('%s', 'now') AS INTEGER) * 1000
      WHERE draft IS NOT NULL AND draft_saved_at IS NULL
    ''');
  }

  static Future<void> _createReviewTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE review_items (
        lesson_id TEXT NOT NULL REFERENCES lessons(id) ON DELETE CASCADE,
        exercise_id TEXT NOT NULL,
        revision INTEGER NOT NULL,
        due_day INTEGER NOT NULL,
        interval_step INTEGER NOT NULL DEFAULT 0,
        wrong_count INTEGER NOT NULL DEFAULT 1,
        last_attempt_day INTEGER NOT NULL,
        PRIMARY KEY (lesson_id, exercise_id)
      )
    ''');
    await db.execute(
      'CREATE INDEX review_items_due_idx ON review_items(due_day, wrong_count DESC)',
    );
  }

  Future<void> _seedCatalog(List<LessonContent> lessons) async {
    await _database.transaction((txn) async {
      final worlds = <String, int>{};
      final phases = <String, int>{};
      final phaseCounts = <String, int>{};
      for (final lesson in lessons) {
        worlds.putIfAbsent(lesson.worldId, () => worlds.length + 1);
        phases.putIfAbsent(
          lesson.phaseId,
          () => (phaseCounts[lesson.worldId] ?? 0) + 1,
        );
        phaseCounts[lesson.worldId] = phases[lesson.phaseId]!;
      }

      for (final entry in worlds.entries) {
        final current = await txn.query(
          'worlds',
          where: 'id = ?',
          whereArgs: [entry.key],
          limit: 1,
        );
        if (current.isEmpty) {
          await txn.insert('worlds', {
            'id': entry.key,
            'position': entry.value,
            'title': _worldTitle(entry.key),
          });
        }
      }

      final insertedPhases = <String, int>{};
      for (final lesson in lessons) {
        final phasePosition = insertedPhases.putIfAbsent(
          lesson.phaseId,
          () => phases[lesson.phaseId]!,
        );
        final currentPhase = await txn.query(
          'phases',
          where: 'id = ?',
          whereArgs: [lesson.phaseId],
          limit: 1,
        );
        if (currentPhase.isEmpty) {
          await txn.insert('phases', {
            'id': lesson.phaseId,
            'world_id': lesson.worldId,
            'position': phasePosition,
            'title': lesson.title,
          });
        }

        final currentLesson = await txn.query(
          'lessons',
          where: 'id = ?',
          whereArgs: [lesson.id],
          limit: 1,
        );
        final payload = jsonEncode(lesson.data);
        if (currentLesson.isEmpty) {
          await txn.insert('lessons', {
            'id': lesson.id,
            'phase_id': lesson.phaseId,
            'position': lesson.position,
            'title': lesson.title,
            'payload': payload,
          });
        } else if (currentLesson.single['payload'] != payload) {
          await txn.update(
            'user_progress',
            {'draft_payload': currentLesson.single['payload']},
            where:
                'lesson_id = ? AND draft IS NOT NULL AND draft_payload IS NULL',
            whereArgs: [lesson.id],
          );
          await txn.update(
            'lessons',
            {'title': lesson.title, 'payload': payload},
            where: 'id = ?',
            whereArgs: [lesson.id],
          );
        }
        await txn.insert('user_progress', {
          'lesson_id': lesson.id,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
  }

  static String _worldTitle(String id) => switch (id) {
    'fundamentos' => 'Fundamentos e Lógica Pura',
    'controle' => 'Controle de Fluxo',
    'poo' => 'Modularização e POO',
    'estaticas' => 'Estruturas Lineares Estáticas',
    'ed1' => 'Estrutura de Dados 1',
    _ => id,
  };

  Future<void> _migrateLegacy(
    String? legacyProgress,
    int? legacyGoal,
    String? legacyDraft,
  ) async {
    if (legacyProgress == null && legacyGoal == null && legacyDraft == null) {
      return;
    }
    final exists = await _database.query(
      'user_state',
      where: 'id = ?',
      whereArgs: [_stateId],
      limit: 1,
    );
    final state = exists.single;
    if (state['legacy_migrated'] == 1) return;

    await _database.transaction((txn) async {
      if (legacyProgress != null && state['xp'] == 0) {
        final legacy = jsonDecode(legacyProgress) as Map<String, dynamic>;
        final xp = _nonNegative(legacy['xp']);
        await txn.update(
          'user_state',
          {
            'xp': xp,
            'day': _nullableInteger(legacy['day']),
            'streak': _nonNegative(legacy['streak']),
          },
          where: 'id = ?',
          whereArgs: [_stateId],
        );
        if (xp > 0) {
          await txn.update(
            'user_progress',
            {'completed': 1, 'xp_awarded': 0},
            where: 'lesson_id = ?',
            whereArgs: ['pilhas-lifo'],
          );
        }
      }
      if (legacyGoal != null && (state['daily_goal'] as int) == 10) {
        await txn.update(
          'user_state',
          {'daily_goal': legacyGoal},
          where: 'id = ?',
          whereArgs: [_stateId],
        );
      }
      if (legacyDraft != null) {
        final draft = jsonDecode(legacyDraft);
        final normalizedDraft = draft is Map<String, dynamic>
            ? jsonEncode({...draft, 'lives': draft['lives'] ?? 5})
            : jsonEncode({'response': draft, 'lives': 5});
        await txn.update(
          'user_progress',
          {
            'draft': normalizedDraft,
            'draft_saved_at': DateTime.now().millisecondsSinceEpoch,
            'lives': 5,
          },
          where: 'lesson_id = ?',
          whereArgs: ['pilhas-lifo'],
        );
      }
      await txn.update(
        'user_state',
        {'legacy_migrated': 1},
        where: 'id = ?',
        whereArgs: [_stateId],
      );
    });
  }

  static int _nonNegative(Object? value) =>
      value is int && value >= 0 ? value : 0;

  static int? _nullableInteger(Object? value) => value is int ? value : null;

  Map<String, Object?> get _state => _cachedState;

  Map<String, Object?> _cachedState = const {
    'xp': 0,
    'day': null,
    'streak': 0,
    'daily_goal': 10,
    'playground': '',
  };
  final Map<String, bool> _completion = {};
  final Map<String, String?> _drafts = {};
  final Map<String, LessonContent> _draftLessons = {};
  final Map<String, int> _lives = {};
  List<ReviewItem> _dailyReview = const [];
  int? _dailyReviewClaimDay;

  Future<void> _refreshProgress() async {
    final rows = await _database.query('user_progress');
    _completion.clear();
    _drafts.clear();
    _draftLessons.clear();
    _lives.clear();
    for (final row in rows) {
      final id = row['lesson_id'] as String;
      _completion[id] = row['completed'] == 1;
      _drafts[id] = row['draft'] as String?;
      final draftPayload = row['draft_payload'] as String?;
      if (draftPayload != null && _drafts[id] != null) {
        _draftLessons[id] = LessonContent.parse(draftPayload);
      }
      _lives[id] = row['lives'] as int;
    }
  }

  Future<void> _refreshReviewItems() async {
    final keys = <String>{};
    final selected = <ReviewItem>[];
    final byId = {for (final lesson in lessons) lesson.id: lesson};
    final allRows = await _database.query('review_items');
    for (final row in allRows) {
      final lesson = byId[row['lesson_id']];
      if (lesson != null && row['revision'] == lesson.revision) {
        final exerciseId = row['exercise_id'] as String;
        if (lesson.exercises.any((item) => item.data['id'] == exerciseId)) {
          keys.add(_reviewKey(lesson.id, exerciseId));
        }
      }
    }
    final rows = await _database.query(
      'review_items',
      where: 'due_day <= ?',
      whereArgs: [_today],
      orderBy: 'due_day, wrong_count DESC, last_attempt_day',
    );

    for (final row in rows) {
      if (selected.length == 5) break;
      final lesson = byId[row['lesson_id']];
      if (lesson == null) continue;
      if (row['revision'] != lesson.revision) continue;
      final exerciseId = row['exercise_id'] as String;
      final exercise = lesson.exercises
          .where((item) => item.data['id'] == exerciseId)
          .firstOrNull;
      if (exercise == null) continue;
      selected.add(ReviewItem(lesson: lesson, exercise: exercise));
    }

    final fallback = [
      for (final lesson in lessons.where((item) => isComplete(item.id)))
        for (final exercise in lesson.exercises)
          if (!keys.contains(
            _reviewKey(lesson.id, exercise.data['id'] as String),
          ))
            ReviewItem(lesson: lesson, exercise: exercise),
    ];
    fallback.shuffle(math.Random(_today));
    for (final item in fallback) {
      if (selected.length == 5) break;
      selected.add(item);
    }
    _dailyReview = List.unmodifiable(selected);
    _dailyReviewClaimDay = _state['daily_review_claim_day'] as int?;
  }

  static String _reviewKey(String lessonId, String exerciseId) =>
      '$lessonId/$exerciseId';

  Future<void> refreshDailyReview() async {
    await refreshState();
    await _refreshReviewItems();
  }

  Future<void> refreshState() async {
    final rows = await _database.query(
      'user_state',
      where: 'id = ?',
      whereArgs: [_stateId],
      limit: 1,
    );
    _cachedState = Map<String, Object?>.of(rows.single);
  }

  int get xp => _state['xp'] as int;
  int get dailyGoal => _state['daily_goal'] as int;
  String get playground => _state['playground'] as String;
  bool get hasPlaygroundDraft =>
      _state['playground_edited'] == 1 || playground.isNotEmpty;

  int get streak {
    final lastDay = _state['day'] as int?;
    if (lastDay == null) return 0;
    final elapsed = _today - lastDay;
    return elapsed >= 0 && elapsed <= 1 ? _state['streak'] as int : 0;
  }

  int get _today {
    final now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
  }

  bool isComplete(String lessonId) => _completion[lessonId] ?? false;

  bool isPlacementWaived(String lessonId) {
    final lesson = lessons.where((item) => item.id == lessonId).firstOrNull;
    return lesson != null && _isWorldWaived(lesson.worldId);
  }

  int get waivedLessons => lessons
      .where((lesson) => isPlacementWaived(lesson.id) && !isComplete(lesson.id))
      .length;

  bool isUnlocked(String lessonId) {
    final index = lessons.indexWhere((lesson) => lesson.id == lessonId);
    if (index < 0 || isComplete(lessonId)) return index >= 0;
    final worldId = lessons[index].worldId;
    final firstInWorld = lessons.indexWhere(
      (lesson) => lesson.worldId == worldId,
    );
    // The pilot shipped with the first ED1 lesson already available.
    // Keep learners who completed it able to continue in that world.
    final firstPrerequisite = isComplete(lessons[firstInWorld].id) &&
            !_legacyAccess.contains(worldId)
        ? firstInWorld
        : 0;
    if (index == firstInWorld && _legacyAccess.contains(worldId)) return true;
    return lessons
        .getRange(firstPrerequisite, index)
        .every(
          (lesson) => isComplete(lesson.id) || _isWorldWaived(lesson.worldId),
        );
  }

  final Set<String> _legacyAccess = {};
  List<String> get legacyAccessWorlds => List.unmodifiable(_legacyAccess);

  final Set<String> _placedWorlds = {};
  List<String> get placedWorlds => List.unmodifiable(_placedWorlds);

  Map<String, int> get _worldPositions {
    final positions = <String, int>{};
    for (final lesson in lessons) {
      positions.putIfAbsent(lesson.worldId, () => positions.length + 1);
    }
    return positions;
  }

  bool _isWorldWaived(String worldId) {
    final positions = _worldPositions;
    final position = positions[worldId];
    if (position == null) return false;
    return _placedWorlds.any((target) {
      final targetPosition = positions[target];
      return targetPosition != null && position < targetPosition;
    });
  }

  /// Uncompleted lessons in earlier worlds that the placement test must cover.
  List<LessonContent> placementPrerequisites(String targetWorldId) {
    final positions = _worldPositions;
    final targetPosition = positions[targetWorldId];
    if (targetPosition == null) {
      throw ArgumentError('Mundo fora do catálogo: $targetWorldId');
    }
    return List.unmodifiable(
      lessons.where((lesson) {
        return positions[lesson.worldId]! < targetPosition &&
            !isComplete(lesson.id) &&
            !_isWorldWaived(lesson.worldId);
      }),
    );
  }

  bool isPlacementAvailable(String targetWorldId) =>
      placementPrerequisites(targetWorldId).isNotEmpty;

  /// Records a passed test as a waiver; it never awards XP or completion.
  Future<void> passPlacement(String targetWorldId) async {
    // Repeated result callbacks (or a retry after app resume) are harmless.
    if (_placedWorlds.contains(targetWorldId)) return;
    if (!isPlacementAvailable(targetWorldId)) {
      throw StateError('Não há pré-requisitos pendentes para nivelar.');
    }
    await _database.insert('placement_passes', {
      'target_world_id': targetWorldId,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    _placedWorlds.add(targetWorldId);
  }

  final Set<String> _proficientWorlds = {};
  List<String> get proficientWorlds => List.unmodifiable(_proficientWorlds);

  bool isWorldComplete(String worldId) {
    final worldLessons = lessons.where((lesson) => lesson.worldId == worldId);
    return worldLessons.isNotEmpty &&
        worldLessons.every((lesson) => isComplete(lesson.id));
  }

  String? projectCode(String worldId) => _projectCodes[worldId];

  final Map<String, String> _projectCodes = {};
  final Set<String> _completedProjects = {};

  bool isProjectComplete(String worldId) =>
      _completedProjects.contains(worldId);

  Future<void> saveProjectCode(String worldId, String code) async {
    if (code.runes.length > 32768) {
      throw const FormatException(
        'O código do projeto excede 32768 caracteres.',
      );
    }
    if (!lessons.any((lesson) => lesson.worldId == worldId)) {
      throw ArgumentError('Mundo fora do catálogo: $worldId');
    }
    await _database.rawInsert(
      '''INSERT INTO projects (world_id, code) VALUES (?, ?)
         ON CONFLICT(world_id) DO UPDATE SET code = excluded.code''',
      [worldId, code],
    );
    _projectCodes[worldId] = code;
  }

  Future<void> completeProject(String worldId) async {
    if (!lessons.any((lesson) => lesson.worldId == worldId)) {
      throw ArgumentError('Mundo fora do catálogo: $worldId');
    }
    await _database.transaction((txn) async {
      final completed = await txn.query(
        'user_progress',
        columns: ['lesson_id'],
        where: 'completed = 1',
      );
      final completedIds = completed.map((row) => row['lesson_id']).toSet();
      final worldLessons = lessons.where((lesson) => lesson.worldId == worldId);
      if (worldLessons.isEmpty ||
          !worldLessons.every((lesson) => completedIds.contains(lesson.id))) {
        throw StateError('Conclua as fases deste mundo antes do projeto.');
      }
      await txn.rawInsert(
        '''INSERT INTO projects (world_id, completed) VALUES (?, 1)
           ON CONFLICT(world_id) DO UPDATE SET completed = 1''',
        [worldId],
      );
    });
    _completedProjects.add(worldId);
  }

  Future<void> _refreshProjects() async {
    final rows = await _database.query('projects');
    _projectCodes
      ..clear()
      ..addEntries(
        rows.map(
          (row) => MapEntry(row['world_id'] as String, row['code'] as String),
        ),
      );
    _completedProjects
      ..clear()
      ..addAll(
        rows
            .where((row) => row['completed'] == 1)
            .map((row) => row['world_id'] as String),
      );
  }

  Future<void> passProficiency(String worldId) async {
    if (!isWorldComplete(worldId)) {
      throw StateError('Conclua as fases deste mundo antes da prova final.');
    }
    await _database.insert('proficiency_passes', {
      'world_id': worldId,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    _proficientWorlds.add(worldId);
  }

  Future<void> _refreshPlacementPasses() async {
    final rows = await _database.query('placement_passes');
    _placedWorlds
      ..clear()
      ..addAll(rows.map((row) => row['target_world_id'] as String));
    final proficiency = await _database.query('proficiency_passes');
    _proficientWorlds
      ..clear()
      ..addAll(proficiency.map((row) => row['world_id'] as String));
    final legacy = await _database.query('legacy_access');
    _legacyAccess
      ..clear()
      ..addAll(legacy.map((row) => row['world_id'] as String));
  }

  int get completedPhases {
    final completed = <String>{};
    final phases = <String, List<LessonContent>>{};
    for (final lesson in lessons) {
      phases.putIfAbsent(lesson.phaseId, () => []).add(lesson);
    }
    for (final entry in phases.entries) {
      if (entry.value.every((lesson) => isComplete(lesson.id))) {
        completed.add(entry.key);
      }
    }
    return completed.length;
  }

  String? draft(LessonContent lesson) => _drafts[lesson.id];

  List<ReviewItem> get dailyReview =>
      dailyReviewClaimed ? const [] : _dailyReview;

  bool get dailyReviewClaimed => _dailyReviewClaimDay == _today;

  LessonContent lessonForAttempt(LessonContent lesson) =>
      _draftLessons[lesson.id] ?? lesson;

  int? lives(LessonContent lesson) => _lives[lesson.id];

  Future<void> saveDraft(
    LessonContent lesson,
    String? draft, {
    required int lives,
  }) async {
    if (lives < 0 || lives > 5) {
      throw RangeError.range(lives, 0, 5, 'lives');
    }
    await _database.update(
      'user_progress',
      {
        'draft': draft,
        'lives': lives,
        'draft_saved_at': draft == null
            ? null
            : DateTime.now().millisecondsSinceEpoch,
        if (draft == null) 'draft_payload': null,
      },
      where: 'lesson_id = ?',
      whereArgs: [lesson.id],
    );
    _drafts[lesson.id] = draft;
    if (draft == null) _draftLessons.remove(lesson.id);
    _lives[lesson.id] = lives;
  }

  Future<void> recordReviewAttempt(
    LessonContent lesson,
    Exercise exercise, {
    required bool correct,
  }) async {
    final exerciseId = exercise.data['id'] as String;
    final rows = await _database.query(
      'review_items',
      where: 'lesson_id = ? AND exercise_id = ?',
      whereArgs: [lesson.id, exerciseId],
      limit: 1,
    );
    final today = _today;
    if (!correct) {
      final priorWrongCount = rows.isEmpty
          ? 0
          : rows.single['wrong_count'] as int;
      await _database.insert('review_items', {
        'lesson_id': lesson.id,
        'exercise_id': exerciseId,
        'revision': lesson.revision,
        'due_day': today + 1,
        'interval_step': 0,
        'wrong_count': priorWrongCount + 1,
        'last_attempt_day': today,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } else if (rows.isNotEmpty) {
      final step = ((rows.single['interval_step'] as int) + 1).clamp(1, 3);
      const delays = [0, 3, 7, 14];
      await _database.update(
        'review_items',
        {
          'revision': lesson.revision,
          'due_day': today + delays[step],
          'interval_step': step,
          'wrong_count': 0,
          'last_attempt_day': today,
        },
        where: 'lesson_id = ? AND exercise_id = ?',
        whereArgs: [lesson.id, exerciseId],
      );
    }
    await _refreshReviewItems();
  }

  Future<int> completeDailyReview(List<ReviewItem> items) async {
    if (items.isEmpty) return 0;
    var recoveredLessonId = '';
    var earned = 0;
    late Map<String, Object?> state;
    await _database.transaction((txn) async {
      final current = (await txn.query(
        'user_state',
        where: 'id = ?',
        whereArgs: [_stateId],
        limit: 1,
      )).single;
      final today = _today;
      if (current['daily_review_claim_day'] == today) {
        earned = 0;
      } else {
        earned = 15;
        final previousDay = current['day'] as int?;
        final streak = previousDay == today
            ? current['streak'] as int
            : previousDay == today - 1
            ? (current['streak'] as int) + 1
            : 1;
        await txn.update(
          'user_state',
          {
            'xp': (current['xp'] as int) + earned,
            'day': today,
            'streak': streak,
            'daily_review_claim_day': today,
          },
          where: 'id = ?',
          whereArgs: [_stateId],
        );
        final activeDraft = await txn.query(
          'user_progress',
          columns: ['lesson_id'],
          where: 'completed = 0 AND draft IS NOT NULL',
          orderBy: 'draft_saved_at DESC, rowid DESC',
          limit: 1,
        );
        final target = activeDraft.isNotEmpty
            ? activeDraft.single['lesson_id'] as String
            : (await txn.query(
                    'user_progress',
                    columns: ['lesson_id'],
                    where: 'completed = 0 AND lives < 5',
                    orderBy: 'rowid',
                    limit: 1,
                  )).firstOrNull?['lesson_id']
                  as String?;
        if (target != null) {
          recoveredLessonId = target;
          await txn.update(
            'user_progress',
            {'lives': 5},
            where: 'lesson_id = ?',
            whereArgs: [target],
          );
        }
      }
      state = Map<String, Object?>.of(
        (await txn.query(
          'user_state',
          where: 'id = ?',
          whereArgs: [_stateId],
          limit: 1,
        )).single,
      );
    });
    _cachedState = state;
    _dailyReviewClaimDay = state['daily_review_claim_day'] as int?;
    if (recoveredLessonId.isNotEmpty) _lives[recoveredLessonId] = 5;
    return earned;
  }

  Future<int> complete(LessonContent lesson) async {
    late int earned;
    late Map<String, Object?> state;
    await _database.transaction((txn) async {
      final rows = await txn.query(
        'user_progress',
        where: 'lesson_id = ?',
        whereArgs: [lesson.id],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw ArgumentError('Lição fora do catálogo: ${lesson.id}');
      }
      final record = rows.single;
      if (record['completed'] == 1) {
        earned = 0;
        await txn.update(
          'user_progress',
          {
            'draft': null,
            'draft_payload': null,
            'draft_saved_at': null,
            'lives': 5,
          },
          where: 'lesson_id = ?',
          whereArgs: [lesson.id],
        );
      } else {
        earned = lesson.xp;
        await txn.update(
          'user_progress',
          {
            'completed': 1,
            'xp_awarded': earned,
            'draft': null,
            'draft_payload': null,
            'draft_saved_at': null,
            'lives': 5,
          },
          where: 'lesson_id = ?',
          whereArgs: [lesson.id],
        );
      }
      final current = (await txn.query(
        'user_state',
        where: 'id = ?',
        whereArgs: [_stateId],
        limit: 1,
      )).single;
      final previousDay = current['day'] as int?;
      final today = _today;
      final streak = previousDay == today
          ? current['streak'] as int
          : previousDay == today - 1
          ? (current['streak'] as int) + 1
          : 1;
      await txn.update(
        'user_state',
        {'xp': (current['xp'] as int) + earned, 'day': today, 'streak': streak},
        where: 'id = ?',
        whereArgs: [_stateId],
      );
      state = Map<String, Object?>.of(
        (await txn.query(
          'user_state',
          where: 'id = ?',
          whereArgs: [_stateId],
          limit: 1,
        )).single,
      );
    });
    _cachedState = state;
    _completion[lesson.id] = true;
    _drafts[lesson.id] = null;
    _draftLessons.remove(lesson.id);
    _lives[lesson.id] = 5;
    await _refreshReviewItems();
    return earned;
  }

  Future<void> setDailyGoal(int value) async {
    if (value <= 0) throw RangeError.value(value, 'value', 'Must be positive');
    await _database.update(
      'user_state',
      {'daily_goal': value},
      where: 'id = ?',
      whereArgs: [_stateId],
    );
    await refreshState();
  }

  Future<void> setPlayground(String code) async {
    await _database.update(
      'user_state',
      {'playground': code, 'playground_edited': 1},
      where: 'id = ?',
      whereArgs: [_stateId],
    );
    await refreshState();
  }

  Future<void> resetProgress() async {
    await _database.transaction((txn) async {
      await txn.delete('review_items');
      await txn.delete('placement_passes');
      await txn.delete('proficiency_passes');
      await txn.delete('legacy_access');
      await txn.delete('projects');
      await txn.update('user_progress', {
        'completed': 0,
        'xp_awarded': 0,
        'draft': null,
        'draft_payload': null,
        'draft_saved_at': null,
        'lives': 5,
      });
      await txn.update(
        'user_state',
        {
          'xp': 0,
          'day': null,
          'streak': 0,
          'legacy_migrated': 1,
          'daily_review_claim_day': null,
        },
        where: 'id = ?',
        whereArgs: [_stateId],
      );
    });
    await refreshState();
    await _refreshProgress();
    await _refreshPlacementPasses();
    await _refreshReviewItems();
    await _refreshProjects();
  }

  Future<Map<String, Object?>> readBackupData() async {
    return _database.transaction((txn) async {
      final state = (await txn.query(
        'user_state',
        where: 'id = ?',
        whereArgs: [_stateId],
        limit: 1,
      )).single;
      final progress = await txn.query('user_progress', orderBy: 'lesson_id');
      final reviews = await txn.query(
        'review_items',
        orderBy: 'lesson_id, exercise_id',
      );
      final placementPasses = await txn.query(
        'placement_passes',
        orderBy: 'target_world_id',
      );
      return {
        'userState': {
          'xp': state['xp'],
          'day': state['day'],
          'streak': state['streak'],
          'dailyGoal': state['daily_goal'],
          'playground': state['playground'],
          'playgroundEdited': state['playground_edited'],
          'dailyReviewClaimDay': state['daily_review_claim_day'],
        },
        'userProgress': [
          for (final row in progress)
            {
              'lessonId': row['lesson_id'],
              'completed': row['completed'],
              'xpAwarded': row['xp_awarded'],
              'draft': row['draft'],
              'draftPayload': row['draft_payload'],
              'draftSavedAt': row['draft_saved_at'],
              'lives': row['lives'],
            },
        ],
        'reviewItems': [
          for (final row in reviews)
            {
              'lessonId': row['lesson_id'],
              'exerciseId': row['exercise_id'],
              'revision': row['revision'],
              'dueDay': row['due_day'],
              'intervalStep': row['interval_step'],
              'wrongCount': row['wrong_count'],
              'lastAttemptDay': row['last_attempt_day'],
            },
        ],
        'proficiencyPasses': [
          for (final row in await txn.query(
            'proficiency_passes',
            orderBy: 'world_id',
          ))
            row['world_id'],
        ],
        'placementPasses': [
          for (final row in placementPasses) row['target_world_id'],
        ],
        'legacyAccessWorlds': [
          for (final row in await txn.query(
            'legacy_access',
            orderBy: 'world_id',
          ))
            row['world_id'],
        ],
        'projects': [
          for (final row in await txn.query('projects', orderBy: 'world_id'))
            {
              'worldId': row['world_id'],
              'code': row['code'],
              'completed': row['completed'],
            },
        ],
      };
    });
  }

  Future<void> restoreBackupData(Map<String, dynamic> data) async {
    final progress = data['userProgress'] as List<dynamic>;
    final reviews = data['reviewItems'] as List<dynamic>;
    final state = data['userState'] as Map<String, dynamic>;
    final lessonIds = _lessons.map((lesson) => lesson.id).toSet();
    final progressIds = <String>{};
    for (final item in progress.cast<Map<String, dynamic>>()) {
      final lessonId = item['lessonId'] as String;
      if (!lessonIds.contains(lessonId) || !progressIds.add(lessonId)) {
        throw const FormatException(
          'O backup contém fases desconhecidas ou repetidas.',
        );
      }
    }
    final legacyCatalog = _isLegacyBackup(progressIds);
    if (progressIds.length != lessonIds.length && !legacyCatalog) {
      throw const FormatException(
        'O catálogo do backup não corresponde a este app.',
      );
    }
    final reviewKeys = <String>{};
    for (final item in reviews.cast<Map<String, dynamic>>()) {
      final lessonId = item['lessonId'] as String;
      final exerciseId = item['exerciseId'] as String;
      if (!lessonIds.contains(lessonId) ||
          exerciseId.isEmpty ||
          !reviewKeys.add('$lessonId/$exerciseId')) {
        throw const FormatException(
          'O backup contém questões desconhecidas ou repetidas.',
        );
      }
    }
    final placementPasses = data['placementPasses'] as List<dynamic>? ?? [];
    final proficiencyPasses = data['proficiencyPasses'] as List<dynamic>? ?? [];
    final legacyAccessWorlds =
        data['legacyAccessWorlds'] as List<dynamic>? ??
        _inferLegacyAccess(progress);
    final projectRows = data['projects'] as List<dynamic>? ?? const [];
    final validWorlds = lessons.map((lesson) => lesson.worldId).toSet();
    if (placementPasses.any(
      (worldId) => worldId is! String || !validWorlds.contains(worldId),
    )) {
      throw const FormatException('O backup contém nivelamentos inválidos.');
    }
    if (legacyAccessWorlds.any(
      (worldId) =>
          worldId is! String ||
          !validWorlds.contains(worldId) ||
          legacyAccessWorlds.where((item) => item == worldId).length > 1,
    )) {
      throw const FormatException('O backup contém acessos inválidos.');
    }

    final completed = {
      for (final row in progress.cast<Map<String, dynamic>>())
        if (row['completed'] == 1) row['lessonId'],
    };
    final historicalProofIds = _legacyPhaseIds();
    final proofLessonIds = historicalProofIds.length == 16
        ? historicalProofIds
        : lessonIds;
    final uniquePasses = <String>{};
    if (proficiencyPasses.any(
      (worldId) =>
          worldId is! String ||
          !validWorlds.contains(worldId) ||
          !uniquePasses.add(worldId) ||
          lessons.any(
            (lesson) =>
                lesson.worldId == worldId &&
                proofLessonIds.contains(lesson.id) &&
                !completed.contains(lesson.id),
          ),
    )) {
      throw const FormatException('O backup contém provas finais inválidas.');
    }

    final projectWorlds = <String>{};
    for (final raw in projectRows) {
      if (raw is! Map<String, dynamic> ||
          raw['worldId'] is! String ||
          !validWorlds.contains(raw['worldId']) ||
          !projectWorlds.add(raw['worldId'] as String) ||
          raw['code'] is! String ||
          (raw['code'] as String).runes.length > 32768 ||
          raw['completed'] is! int ||
          !{0, 1}.contains(raw['completed'])) {
        throw const FormatException('O backup contém projetos inválidos.');
      }
      if (raw['completed'] == 1 &&
          lessons.any(
            (lesson) =>
                lesson.worldId == raw['worldId'] &&
                !completed.contains(lesson.id),
          )) {
        throw const FormatException('O backup conclui um projeto incompleto.');
      }
    }

    await _database.transaction((txn) async {
      await txn.delete('review_items');
      await txn.delete('placement_passes');
      await txn.delete('proficiency_passes');
      await txn.delete('legacy_access');
      await txn.delete('projects');
      await txn.update('user_progress', {
        'completed': 0,
        'xp_awarded': 0,
        'draft': null,
        'draft_payload': null,
        'draft_saved_at': null,
        'lives': 5,
      });
      for (final item in progress.cast<Map<String, dynamic>>()) {
        await txn.update(
          'user_progress',
          {
            'completed': item['completed'],
            'xp_awarded': item['xpAwarded'],
            'draft': item['draft'],
            'draft_payload': item['draftPayload'],
            'draft_saved_at': item['draftSavedAt'],
            'lives': item['lives'],
          },
          where: 'lesson_id = ?',
          whereArgs: [item['lessonId']],
        );
      }
      for (final item in reviews.cast<Map<String, dynamic>>()) {
        await txn.insert('review_items', {
          'lesson_id': item['lessonId'],
          'exercise_id': item['exerciseId'],
          'revision': item['revision'],
          'due_day': item['dueDay'],
          'interval_step': item['intervalStep'],
          'wrong_count': item['wrongCount'],
          'last_attempt_day': item['lastAttemptDay'],
        });
      }
      for (final worldId in placementPasses.cast<String>()) {
        await txn.insert('placement_passes', {'target_world_id': worldId});
      }
      for (final worldId in proficiencyPasses.cast<String>()) {
        await txn.insert('proficiency_passes', {'world_id': worldId});
      }
      for (final worldId in legacyAccessWorlds.cast<String>()) {
        await txn.insert('legacy_access', {'world_id': worldId});
      }
      for (final item in projectRows.cast<Map<String, dynamic>>()) {
        await txn.insert('projects', {
          'world_id': item['worldId'],
          'code': item['code'],
          'completed': item['completed'],
        });
      }
      await txn.update(
        'user_state',
        {
          'xp': state['xp'],
          'day': state['day'],
          'streak': state['streak'],
          'daily_goal': state['dailyGoal'],
          'playground': state['playground'],
          'playground_edited': state['playgroundEdited'],
          'daily_review_claim_day': state['dailyReviewClaimDay'],
          'legacy_migrated': 1,
        },
        where: 'id = ?',
        whereArgs: [_stateId],
      );
    });
    await refreshState();
    await _refreshProgress();
    await _refreshPlacementPasses();
    await _refreshReviewItems();
    await _refreshProjects();
  }

  List<dynamic> _inferLegacyAccess(List<dynamic> progress) {
    final suppliedIds = <String>{
      for (final row in progress.cast<Map<String, dynamic>>())
        row['lessonId'] as String,
    };
    final completed = <String>{
      for (final row in progress.cast<Map<String, dynamic>>())
        if (row['completed'] == 1) row['lessonId'] as String,
    };
    final legacyIds = _legacyPhaseIds();
    if (!_isLegacyBackup(suppliedIds)) return const [];
    for (final lesson in _lessons) {
      if (legacyIds.contains(lesson.id) && !completed.contains(lesson.id)) {
        return [lesson.worldId];
      }
    }
    return const [];
  }

  bool _isLegacyBackup(Set<String> ids) {
    final legacyIds = _legacyPhaseIds();
    return legacyIds.length == 16 &&
        ids.length == 16 &&
        ids.containsAll(legacyIds) &&
        legacyIds.containsAll(ids);
  }

  Set<String> _legacyPhaseIds() {
    final legacyIds = <String>{};
    for (final worldId in _lessons.map((lesson) => lesson.worldId).toSet()) {
      final phases = _lessons
          .where((lesson) => lesson.worldId == worldId)
          .map((lesson) => lesson.phaseId)
          .toSet()
          .toList();
      for (final lesson in _lessons.where((item) => item.worldId == worldId)) {
        if (phases.indexOf(lesson.phaseId) < phases.length - 2) {
          legacyIds.add(lesson.id);
        }
      }
    }
    return legacyIds;
  }

  Future<void> close() => _database.close();
}

class ReviewItem {
  const ReviewItem({required this.lesson, required this.exercise});

  final LessonContent lesson;
  final Exercise exercise;
}
