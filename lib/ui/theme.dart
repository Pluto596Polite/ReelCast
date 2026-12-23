import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/material.dart';

const sea = Color(0xFF0B3B86);
const sea2 = Color(0xFF2C6FD1);
const accent = Color(0xFF1463D8);
const tideBlue = Color(0xFF4AA3DF);
const good = Color(0xFF1FBF75);

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: sea,
    brightness: b,
    primary: dark ? const Color(0xFF8DBBFF) : accent,
    secondary: accent,
    surface: dark ? const Color(0xFF14233D) : Colors.white,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: b);
  final body = GoogleFonts.urbanistTextTheme(base.textTheme);
  TextStyle? cond(TextStyle? s) => GoogleFonts.urbanist(textStyle: s, fontWeight: FontWeight.w700);
  return base.copyWith(
    scaffoldBackgroundColor: dark ? const Color(0xFF0A1528) : const Color(0xFFE6EFFB),
    textTheme: body.copyWith(
      displaySmall: cond(body.displaySmall),
      headlineLarge: cond(body.headlineLarge),
      headlineMedium: cond(body.headlineMedium),
      headlineSmall: cond(body.headlineSmall),
      titleLarge: cond(body.titleLarge),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xFF0A1528) : const Color(0xFFE6EFFB), foregroundColor: scheme.onSurface, elevation: 0, scrolledUnderElevation: 0,
      titleTextStyle: cond(TextStyle(fontSize: 24, color: scheme.onSurface))),
    dialogTheme: DialogThemeData(backgroundColor: scheme.surface),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: scheme.surface),
    cardTheme: CardThemeData(color: scheme.surface, elevation: 0, margin: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.white, minimumSize: const Size(44, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(44, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)))),
    inputDecorationTheme: InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), isDense: true),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface, surfaceTintColor: Colors.transparent, indicatorColor: accent.withValues(alpha: .16)),
  );
}

extension Ctx on BuildContext {
  ColorScheme get cs => Theme.of(this).colorScheme;
  TextTheme get tt => Theme.of(this).textTheme;
  bool get wide => MediaQuery.sizeOf(this).width >= 900;
  Color get muted => Theme.of(this).brightness == Brightness.dark ? const Color(0xFFA3B4CE) : const Color(0xFF52627C);
  Color get chip => Theme.of(this).brightness == Brightness.dark ? const Color(0xFF20335A) : const Color(0xFFEDF3FC);
  void toast(String msg) => ScaffoldMessenger.of(this)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
}
