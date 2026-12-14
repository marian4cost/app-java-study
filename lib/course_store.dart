import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'lesson_content.dart';

class CourseStore {
  CourseStore._(this._database);

  final Database _database;
  late final List<LessonContent> _lessons;
  List<LessonContent> get lessons => _lessons;

  static const _schemaVersion = 2;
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
        },
      ),
    );
    final store = CourseStore._(database);
    try {
      await store._seedCatalog(orderedLessons);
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
        legacy_migrated INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.insert('user_state', {'id': _stateId});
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
          {'draft': normalizedDraft, 'lives': 5},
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

  bool isUnlocked(String lessonId) {
    final index = lessons.indexWhere((lesson) => lesson.id == lessonId);
    if (index < 0 || isComplete(lessonId)) return index >= 0;
    return lessons.take(index).every((lesson) => isComplete(lesson.id));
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
        if (draft == null) 'draft_payload': null,
      },
      where: 'lesson_id = ?',
      whereArgs: [lesson.id],
    );
    _drafts[lesson.id] = draft;
    if (draft == null) _draftLessons.remove(lesson.id);
    _lives[lesson.id] = lives;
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
          {'draft': null, 'draft_payload': null, 'lives': 5},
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
      {'playground': code},
      where: 'id = ?',
      whereArgs: [_stateId],
    );
    await refreshState();
  }

  Future<void> resetProgress() async {
    await _database.transaction((txn) async {
      await txn.update('user_progress', {
        'completed': 0,
        'xp_awarded': 0,
        'draft': null,
        'draft_payload': null,
        'lives': 5,
      });
      await txn.update(
        'user_state',
        {'xp': 0, 'day': null, 'streak': 0, 'legacy_migrated': 1},
        where: 'id = ?',
        whereArgs: [_stateId],
      );
    });
    await refreshState();
    await _refreshProgress();
  }

  Future<void> close() => _database.close();
}
