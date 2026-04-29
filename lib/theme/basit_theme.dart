import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class BasitTheme {
  static const Color pink = Color(0xFFFFC0CB);
  static const Color mint = Color(0xFFA2D5AB);
  static const Color bgWhite = Color(0xFFFFFFFF);
  static const Color bgSoft = Color(0xFFF0F4F8);
  static const Radius bigRadius = Radius.circular(24);

  static ThemeData get lightTheme {
    final base = ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: bgSoft,
      colorScheme: ColorScheme.fromSeed(
        seedColor: pink,
        primary: pink,
        secondary: mint,
        surface: bgWhite,
      ),
    );

    return base.copyWith(
      textTheme: GoogleFonts.cairoTextTheme(base.textTheme).copyWith(
        bodyLarge: GoogleFonts.cairo(fontWeight: FontWeight.w700),
        bodyMedium: GoogleFonts.cairo(fontWeight: FontWeight.w700),
        titleMedium: GoogleFonts.cairo(fontWeight: FontWeight.w800),
        titleLarge: GoogleFonts.cairo(fontWeight: FontWeight.w800),
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        backgroundColor: bgSoft,
        centerTitle: true,
        titleTextStyle: GoogleFonts.cairo(
          color: Colors.black87,
          fontSize: 24,
          fontWeight: FontWeight.w800,
        ),
      ),
      cardTheme: const CardThemeData(
        color: bgWhite,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(bigRadius),
        ),
      ),
    );
  }
}
