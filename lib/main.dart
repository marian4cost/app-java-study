import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'lesson_content.dart';
import 'lesson_screen.dart';
import 'onboarding.dart';
import 'theme.dart';
import 'trail.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  try {
    final lesson = await LessonContent.load();
    runApp(JavaApp(preferences: preferences, lesson: lesson));
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
    runApp(JavaApp(preferences: preferences));
  }
}

class JavaApp extends StatefulWidget {
  const JavaApp({super.key, required this.preferences, this.lesson});

  final SharedPreferences preferences;
  final LessonContent? lesson;

  @override
  State<JavaApp> createState() => _JavaAppState();
}

class _JavaAppState extends State<JavaApp> {
  static const onboardingKey = 'onboarding.completed';

  @override
  Widget build(BuildContext context) {
    final lesson = widget.lesson;
    return MaterialApp(
      title: 'Java em Prática',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: widget.preferences.getBool(onboardingKey) == true
          ? Trail(
              preferences: widget.preferences,
              lesson: lesson,
              openLesson: (context) async {
                if (lesson == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Não foi possível carregar a lição de Pilhas.',
                      ),
                    ),
                  );
                  return;
                }
                await Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => LessonScreen(
                      content: lesson,
                      preferences: widget.preferences,
                    ),
                  ),
                );
              },
            )
          : Onboarding(
              preferences: widget.preferences,
              onComplete: () async {
                final saved = await widget.preferences.setBool(
                  onboardingKey,
                  true,
                );
                if (saved && mounted) setState(() {});
                return saved;
              },
            ),
    );
  }
}
