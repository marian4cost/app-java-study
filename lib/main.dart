import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'course_store.dart';
import 'lesson_content.dart';
import 'onboarding.dart';
import 'theme.dart';
import 'trail.dart';

const _goals = [10, 15, 25];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final preferences = await SharedPreferences.getInstance();
    final lessons = await LessonContent.loadAll();
    final directory = await getDatabasesPath();
    final goalChoice = preferences.getInt('onboarding.minutes');
    final store = await CourseStore.open(
      factory: databaseFactory,
      path: '$directory/java_course.db',
      lessons: lessons,
      legacyProgress: preferences.getString('learning.progress'),
      legacyDraft: preferences.getString('lesson.pilhas-lifo.1'),
      legacyGoal: goalChoice == null
          ? null
          : _goals.elementAtOrNull(goalChoice),
    );
    runApp(JavaApp(preferences: preferences, store: store));
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
    runApp(
      MaterialApp(
        title: 'Java em Prática',
        theme: buildTheme(),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: ThemeMode.system,
        home: const Scaffold(
          body: Center(child: Text('Não foi possível abrir o curso local.')),
        ),
      ),
    );
  }
}

class JavaApp extends StatefulWidget {
  const JavaApp({super.key, required this.preferences, required this.store});

  final SharedPreferences preferences;
  final CourseStore store;

  @override
  State<JavaApp> createState() => _JavaAppState();
}

class _JavaAppState extends State<JavaApp> {
  static const _onboardingKey = 'onboarding.completed';

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Java em Prática',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: widget.preferences.getBool(_onboardingKey) == true
          ? Trail(store: widget.store)
          : Onboarding(
              preferences: widget.preferences,
              onComplete: () async {
                final minutes =
                    widget.preferences.getInt('onboarding.minutes') ?? 0;
                await widget.store.setDailyGoal(_goals[minutes]);
                final saved = await widget.preferences.setBool(
                  _onboardingKey,
                  true,
                );
                if (saved && mounted) setState(() {});
                return saved;
              },
            ),
    );
  }
}
