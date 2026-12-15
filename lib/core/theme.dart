import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Token warna = web lament (src/routes/layout.css) dan lament-docs (design.ts), bukan style.css mockup.
/// surfaceContainer = --color-surface-1, surfaceContainerHigh = --color-surface-2.
class AppTheme {
  static const Color terracotta = Color(0xFFC07168);

  /// Mockup 222px kalau diperbesar selebar HP membuat teks terlalu besar (body 11px jadi ~19dp).
  /// Teks dan ikon dikecilkan ke ukuran app sungguhan (body ~15dp, ikon ~22dp); tata letak tetap ikut mockup.
  static const textScale = .78;
  static const iconScale = .85;

  // Gelap ([data-theme='dark'])
  static const Color darkBg = Color(0xFF0A0A0C);
  static const Color darkInk = Color(0xFFF2F0EC);
  static const Color darkMuted = Color(0xFFA5A19B);
  static const Color darkSurface = Color(0xFF16161A);
  static const Color darkSurface2 = Color(0xFF1E1E24);
  static const Color darkAccent = Color(0xFFD4847A);

  // Terang ([data-theme='light'])
  static const Color lightBg = Color(0xFFF6F4F1);
  static const Color lightInk = Color(0xFF2B2926);
  static const Color lightMuted = Color(0xFF6B6660);
  static const Color lightSurface = Color(0xFFECE9E4);
  static const Color lightSurface2 = Color(0xFFE3DFD8);
  static const Color lightAccent = terracotta;

  /// Aksen tema (terakota) untuk [b].
  static Color accent(Brightness b) => b == Brightness.dark ? darkAccent : lightAccent;

  /// .ttl: Space Grotesk 700, line-height 1.1, letter-spacing -0.01em.
  static TextStyle ttl(double size, {Color? color}) => GoogleFonts.spaceGrotesk(
      fontSize: size * textScale, height: 1.1, fontWeight: FontWeight.w700, letterSpacing: -.01 * size * textScale, color: color);

  /// .sub: Space Grotesk 600.
  static TextStyle sub(double size, {Color? color}) =>
      GoogleFonts.spaceGrotesk(fontSize: size * textScale, height: 1.2, fontWeight: FontWeight.w600, color: color);

  /// Teks badan .sc: DM Sans, line-height 1.3.
  /// Web memakai DM Sans opsz 9 (garis lebih tebal di ukuran kecil); Flutter dapat opsz 14,
  /// jadi ketebalan dinaikkan satu tingkat supaya sama di layar (dicek berdampingan).
  static TextStyle body(double size, {Color? color, FontWeight weight = FontWeight.w400}) => GoogleFonts.dmSans(
      fontSize: size * textScale,
      height: 1.3,
      fontWeight: FontWeight.values[(weight.index + 1).clamp(0, 8)],
      letterSpacing: -.006 * size * textScale, // menahan lebar seperti opsz 9
      color: color);

  /// Huruf L pembuka (buka-app.html .lg): Space Grotesk italic 700.
  static TextStyle logo(double size, {Color? color}) => GoogleFonts.spaceGrotesk(
      fontSize: size, height: 1, fontStyle: FontStyle.italic, fontWeight: FontWeight.w700, color: color);

  static ThemeData get lightTheme =>
      _build(Brightness.light, lightBg, lightSurface, lightSurface2, lightInk, lightMuted, lightAccent);

  static ThemeData get darkTheme =>
      _build(Brightness.dark, darkBg, darkSurface, darkSurface2, darkInk, darkMuted, darkAccent);

  static ThemeData _build(Brightness b, Color bg, Color s, Color s2, Color ink, Color muted, Color accent) {
    return ThemeData(
      brightness: b,
      scaffoldBackgroundColor: bg,
      primaryColor: accent,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: b,
        primary: accent,
        onPrimary: bg,
        surface: bg,
        surfaceContainer: s,
        surfaceContainerHigh: s2,
        onSurface: ink,
        secondary: muted,
        error: b == Brightness.dark ? const Color(0xFFC4716C) : const Color(0xFFB85F5A),
      ),
      textTheme: GoogleFonts.dmSansTextTheme(ThemeData(brightness: b).textTheme).apply(bodyColor: ink, displayColor: ink),
    );
  }
}

/// Satuan mockup: 1 px di layar mockup (lebar 222) = [u] dp di HP ini.
extension MockUnit on BuildContext {
  double get u => MediaQuery.sizeOf(this).width / 222;
  ColorScheme get cs => Theme.of(this).colorScheme;
}
