import 'package:flutter/material.dart';

class SaviDesignSystem {
  static const terra = Color(0xffb4553a);
  static ThemeData theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final colors =
        ColorScheme.fromSeed(seedColor: terra, brightness: brightness).copyWith(
          primary: dark ? const Color(0xffffb59e) : const Color(0xff98432c),
          surface: dark ? const Color(0xff201c1a) : Colors.white,
        );
    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      scaffoldBackgroundColor: dark
          ? const Color(0xff171412)
          : const Color(0xfffaf7f5),
      appBarTheme: AppBarTheme(
        backgroundColor: dark
            ? const Color(0xff171412)
            : const Color(0xfffaf7f5),
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: dark ? colors.outlineVariant : const Color(0xffeae2dd),
          ),
        ),
      ),
    );
  }
}
