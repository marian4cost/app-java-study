import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'onboarding.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(JavaApp(preferences: await SharedPreferences.getInstance()));
}

class JavaApp extends StatefulWidget {
  const JavaApp({super.key, required this.preferences});

  final SharedPreferences preferences;

  @override
  State<JavaApp> createState() => _JavaAppState();
}

class _JavaAppState extends State<JavaApp> {
  static const onboardingKey = 'onboarding.completed';

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Java em Prática',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: widget.preferences.getBool(onboardingKey) == true
          ? const Scaffold(body: Center(child: Text('Trilha Java')))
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
