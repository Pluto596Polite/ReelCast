import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/material.dart';

const sea = Color(0xFF0B3A4A);
const sea2 = Color(0xFF11586B);
const accent = Color(0xFFFF7A3D);
const tideBlue = Color(0xFF4AA3DF);
const good = Color(0xFF1FBF75);

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: sea,
    brightness: b,
    primary: dark ? const Color(0xFF7FC8DA) : sea,
    secondary: accent,
    surface: dark ? const Color(0xFF12222A) : Colors.white,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: b);
  final body = GoogleFonts.barlowTextTheme(base.textTheme);
  TextStyle? cond(TextStyle? s) => GoogleFonts.barlowCondensed(textStyle: s, fontWeight: FontWeight.w700);
  return base.copyWith(
    scaffoldBackgroundColor: dark ? const Color(0xFF0A1418) : const Color(0xFFEEF3F4),
    textTheme: body.copyWith(
      displaySmall: cond(body.displaySmall),
      headlineLarge: cond(body.headlineLarge),
      headlineMedium: cond(body.headlineMedium),
      headlineSmall: cond(body.headlineSmall),
      titleLarge: cond(body.titleLarge),
    ),
    appBarTheme: AppBarTheme(backgroundColor: sea, foregroundColor: Colors.white, elevation: 0, titleTextStyle: cond(const TextStyle(fontSize: 24, color: Colors.white))),
    cardTheme: CardThemeData(elevation: 0, margin: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.white, minimumSize: const Size(44, 46))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(44, 46))),
    inputDecorationTheme: InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), isDense: true),
    navigationBarTheme: NavigationBarThemeData(indicatorColor: accent.withValues(alpha: .18)),
  );
}

extension Ctx on BuildContext {
  ColorScheme get cs => Theme.of(this).colorScheme;
  TextTheme get tt => Theme.of(this).textTheme;
  bool get wide => MediaQuery.sizeOf(this).width >= 900;
  Color get muted => Theme.of(this).brightness == Brightness.dark ? const Color(0xFF93A7AE) : const Color(0xFF5B6D74);
  Color get chip => Theme.of(this).brightness == Brightness.dark ? const Color(0xFF1A2E37) : const Color(0xFFEAF1F3);
  void toast(String msg) => ScaffoldMessenger.of(this)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
}
