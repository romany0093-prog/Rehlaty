import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Travel U brand colours (CSS variables at the top of src/1-head.html).
class C {
  static const navy = Color(0xFF1E3F5B);
  static const navy900 = Color(0xFF1A2E40);
  static const navy700 = Color(0xFF2B5478);
  static const navy100 = Color(0xFFE6EDF3);
  static const teal = Color(0xFF6F9EC6);
  static const teal700 = Color(0xFF3D6C93);
  static const teal50 = Color(0xFFEAF2F9);
  static const sand = Color(0xFFC8A96E);
  static const sand700 = Color(0xFF7E602A);
  static const sand50 = Color(0xFFF6EFE1);
  static const cream = Color(0xFFF7F5F0);
  static const ok = Color(0xFF2C7560);
  static const ok50 = Color(0xFFE6F0ED);
  static const warn = Color(0xFF8F6420);
  static const warn50 = Color(0xFFF6EEDD);
  static const bad = Color(0xFFA8443F);
  static const bad50 = Color(0xFFF8E9E7);
  static const muted = Color(0xFF5E6E7F);
  static const faint = Color(0xFF8795A3);
  static const line = Color(0xFFE2E8EE);
}

Color hexColor(String? s, [Color fallback = C.teal700]) {
  final v = (s ?? '').replaceAll('#', '');
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(v)) return fallback;
  return Color(int.parse('FF$v', radix: 16));
}

ThemeData buildTheme(bool arabic) {
  final body = GoogleFonts.ibmPlexSansArabicTextTheme();
  TextStyle disp(TextStyle? s) => (arabic ? GoogleFonts.alexandria(textStyle: s) : GoogleFonts.marcellus(textStyle: s)).copyWith(color: C.navy, fontWeight: FontWeight.w700);
  final text = body.copyWith(
    headlineLarge: disp(body.headlineLarge),
    headlineMedium: disp(body.headlineMedium),
    headlineSmall: disp(body.headlineSmall),
    titleLarge: disp(body.titleLarge),
    titleMedium: body.titleMedium?.copyWith(color: C.navy, fontWeight: FontWeight.w700),
  ).apply(bodyColor: const Color(0xFF243447));
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: C.navy, primary: C.navy, secondary: C.teal700, tertiary: C.sand, surface: Colors.white, error: C.bad),
    scaffoldBackgroundColor: C.cream,
    textTheme: text,
    appBarTheme: AppBarTheme(backgroundColor: C.cream, foregroundColor: C.navy, elevation: 0, scrolledUnderElevation: 0.5, titleTextStyle: disp(body.titleLarge).copyWith(fontSize: 19)),
    cardTheme: CardThemeData(color: Colors.white, elevation: 0, margin: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: C.line))),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: C.navy, minimumSize: const Size(48, 48), shape: shape, textStyle: const TextStyle(fontWeight: FontWeight.w700))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(foregroundColor: C.navy, minimumSize: const Size(48, 46), shape: shape, side: const BorderSide(color: C.line))),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: C.teal700, textStyle: const TextStyle(fontWeight: FontWeight.w600))),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.teal, width: 2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    chipTheme: ChipThemeData(backgroundColor: Colors.white, selectedColor: C.teal50, side: const BorderSide(color: C.line), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: Colors.white, indicatorColor: C.teal50, labelTextStyle: WidgetStatePropertyAll(const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600))),
    dividerTheme: const DividerThemeData(color: C.line, space: 1),
  );
}
