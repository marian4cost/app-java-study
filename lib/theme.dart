import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const codeBackground = Color(0xFF242B2D);
const codeForeground = Color(0xFFF5F1E8);

extension CourseColors on BuildContext {
  ColorScheme get _courseColors => Theme.of(this).colorScheme;
  bool get isDark => _courseColors.brightness == Brightness.dark;
  Color get background => Theme.of(this).scaffoldBackgroundColor;
  Color get surface => _courseColors.surface;
  Color get border => _courseColors.outline;
  Color get mint => _courseColors.primary;
  Color get amber => _courseColors.secondary;
  Color get muted => _courseColors.onSurfaceVariant;
  Color get ink => _courseColors.onSurface;
  Color get onAccent => _courseColors.onPrimary;
  Color get accentSurface => _courseColors.primaryContainer;
  Color get successSurface =>
      isDark ? const Color(0xFF18382E) : const Color(0xFFD8E7D9);
  Color get successInk =>
      isDark ? const Color(0xFF8DD9BE) : const Color(0xFF236352);
  Color get errorColor => _courseColors.error;
}

ThemeData buildTheme([Brightness brightness = Brightness.light]) {
  final dark = brightness == Brightness.dark;
  final background = dark ? const Color(0xFF131F24) : const Color(0xFFF5F1E8);
  final primary = dark ? const Color(0xFFD0BCFF) : const Color(0xFF473C85);
  final secondary = dark ? const Color(0xFFFFBB9C) : const Color(0xFF9B3A27);
  final onAccent = dark ? const Color(0xFF211637) : const Color(0xFFFFF7E9);
  final colors =
      ColorScheme.fromSeed(seedColor: primary, brightness: brightness).copyWith(
        primary: primary,
        onPrimary: onAccent,
        primaryContainer: dark
            ? const Color(0xFF382D59)
            : const Color(0xFFDED5F2),
        onPrimaryContainer: primary,
        secondary: secondary,
        onSecondary: dark ? const Color(0xFF391B12) : onAccent,
        surface: dark ? const Color(0xFF1D2B32) : const Color(0xFFFFFAF0),
        onSurface: dark ? const Color(0xFFF5F1E8) : const Color(0xFF20282B),
        onSurfaceVariant: dark
            ? const Color(0xFFC1CED2)
            : const Color(0xFF4F5D60),
        outline: dark ? const Color(0xFF647781) : const Color(0xFFC5C9BF),
        error: dark ? const Color(0xFFFFB4A9) : secondary,
      );
  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: background,
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: colors.onSurface,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
      ),
    ),
  );
}
