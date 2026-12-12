import 'package:flutter/material.dart';

const background = Color(0xFF131F24);
const surface = Color(0xFF1D2B32);
const border = Color(0xFF37464F);
const mint = Color(0xFF00E5A8);
const amber = Color(0xFFFF9600);
const muted = Color(0xFFB0C2C9);
const ink = Color(0xFF09251E);
const codeBackground = Color(0xFF0D1117);
const errorColor = Color(0xFFFFA8A6);

ThemeData buildTheme() {
  final colors =
      ColorScheme.fromSeed(
        seedColor: mint,
        brightness: Brightness.dark,
      ).copyWith(
        primary: mint,
        onPrimary: ink,
        secondary: amber,
        onSecondary: ink,
        surface: surface,
        onSurface: const Color(0xFFF2F7F8),
        onSurfaceVariant: muted,
        outline: border,
        error: errorColor,
      );
  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: background,
    fontFamily: 'Roboto',
    appBarTheme: const AppBarTheme(
      backgroundColor: background,
      surfaceTintColor: Colors.transparent,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
      ),
    ),
  );
}
