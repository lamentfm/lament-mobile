import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // Lament accent colors (from /lament CSS)
  static const Color lamentAccentLight = Color(0xFFC07168);
  static const Color lamentAccentDark = Color(0xFFD4847A);

  // Light Theme - Cool white/lavender tones matching cleanMinimalist2
  static const Color lightBg = Color(0xFFF5F3F7);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightTextPrimary = Color(0xFF1A1A1E);
  static const Color lightTextSecondary = Color(0xFF8E8E96);

  // Dark Theme
  static const Color darkBg = Color(0xFF0A0A0C);
  static const Color darkSurface = Color(0xFF151517);
  static const Color darkTextPrimary = Color(0xFFF2F0EC);
  static const Color darkTextSecondary = Color(0xFFA5A19B);

  static ThemeData get lightTheme {
    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: lightBg,
      primaryColor: lamentAccentLight,
      colorScheme: const ColorScheme.light(
        primary: lamentAccentLight,
        surface: lightSurface,
        onSurface: lightTextPrimary,
        secondary: lightTextSecondary,
      ),
      textTheme: GoogleFonts.spaceGroteskTextTheme().copyWith(
        displayLarge: GoogleFonts.spaceGrotesk(
          color: lightTextPrimary,
          fontWeight: FontWeight.bold,
        ),
        bodyLarge: GoogleFonts.dmSans(
          color: lightTextPrimary,
          fontWeight: FontWeight.w600,
        ),
        bodyMedium: GoogleFonts.dmSans(
          color: lightTextSecondary,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: lightTextPrimary),
        titleTextStyle: TextStyle(color: lightTextPrimary),
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: darkBg,
      primaryColor: lamentAccentDark,
      colorScheme: const ColorScheme.dark(
        primary: lamentAccentDark,
        surface: darkSurface,
        onSurface: darkTextPrimary,
        secondary: darkTextSecondary,
      ),
      textTheme: GoogleFonts.spaceGroteskTextTheme().copyWith(
        displayLarge: GoogleFonts.spaceGrotesk(
          color: darkTextPrimary,
          fontWeight: FontWeight.bold,
        ),
        bodyLarge: GoogleFonts.dmSans(
          color: darkTextPrimary,
          fontWeight: FontWeight.w600,
        ),
        bodyMedium: GoogleFonts.dmSans(
          color: darkTextSecondary,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: darkTextPrimary),
        titleTextStyle: TextStyle(color: darkTextPrimary),
      ),
    );
  }
}
