import 'package:flutter/material.dart';

class C {
  static const ink = Color(0xFF1A1A1A);
  static const dark = Color(0xFF1C1C1E);
  static const bg = Color(0xFFF6F5F2);
  static const line = Color(0xFFE4E2DC);
  static const soft = Color(0xFFECEAE4);
  static const muted = Color(0xFF5F5F5F);
  static const faint = Color(0xFFC9C9CC);
  static const green = Color(0xFF1F7A4A);
  static const greenBg = Color(0xFFE6F2EB);
  static const red = Color(0xFFB3261E);
  static const redBg = Color(0xFFFBE6E4);
  static const amber = Color(0xFF8A5A00);
  static const amberBg = Color(0xFFFFF1D6);
  static const sel = Color(0xFFFFF6E2);
}

const myanmarFonts = ['Myanmar Text', 'Noto Sans Myanmar', 'Padauk', 'Pyidaungsu'];

ThemeData buildTheme(Color accent) {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: C.line),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: accent, primary: C.dark, secondary: accent, surface: Colors.white),
    scaffoldBackgroundColor: C.bg,
    fontFamilyFallback: myanmarFonts,
    splashFactory: InkRipple.splashFactory,
    dividerColor: C.line,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(borderSide: const BorderSide(color: C.dark, width: 1.5)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    dialogTheme: DialogTheme(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
  );
}
