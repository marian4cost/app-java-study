import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const background = Color(0xFFF5F1E8);
const surface = Color(0xFFFFFAF0);
const border = Color(0xFFC5C9BF);
const mint = Color(0xFF473C85);
const amber = Color(0xFF9B3A27);
const muted = Color(0xFF4F5D60);
const ink = Color(0xFF20282B);
const codeBackground = Color(0xFF242B2D);
const codeForeground = Color(0xFFF5F1E8);
const onAccent = Color(0xFFFFF7E9);
const accentSurface = Color(0xFFDED5F2);
const successSurface = Color(0xFFD8E7D9);
const successInk = Color(0xFF236352);
const errorColor = Color(0xFF9B3A27);

ThemeData buildTheme() {
  final colors = ColorScheme.fromSeed(seedColor: mint).copyWith(
    primary: mint,
    onPrimary: onAccent,
    primaryContainer: accentSurface,
    onPrimaryContainer: mint,
    secondary: amber,
    onSecondary: onAccent,
    surface: surface,
    onSurface: ink,
    onSurfaceVariant: muted,
    outline: border,
    error: errorColor,
  );
  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: background,
    appBarTheme: const AppBarTheme(
      backgroundColor: background,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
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
