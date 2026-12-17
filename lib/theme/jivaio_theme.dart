import 'package:flutter/material.dart';

abstract final class JivaioColors {
  // Palette principale: superficie chiara, blu scuro e blu d'accento.
  // Gli altri neutri sono sfumature della stessa palette.
  static const page = Color(0xFFF5F7FA);
  static const surface = Color(0xFFFFFFFF);
  static const navy = Color(0xFF102E52);
  static const blue = Color(0xFF30568D);
  static const blueLight = Color(0xFFEAF0F8);
  static const surfaceBlue = blueLight;
  static const text = navy;
  static const secondary = Color(0xFF4C5D70);
  // Scurito per un contrasto di almeno 4.5:1 anche su sfondo azzurro (WCAG AA).
  static const muted = Color(0xFF586979);
  static const border = Color(0xFFD9E1E9);
  // Colori semantici riservati ad avvisi, errori e conferme.
  static const warning = Color(0xFFC48A30);
  // Testo su avvisi di modifica: l'arancio puro non è leggibile in piccolo.
  static const warningText = Color(0xFF8A5A0B);
  // Riquadri di avviso (orari da verificare, nessuna corsa oggi).
  static const noticeSurface = Color(0xFFFAF5EA);
  static const noticeBorder = Color(0xFFE6D9BD);
  static const noticeText = Color(0xFF755214);
  static const danger = Color(0xFFA64040);
  // Un colore per tipo di giorno: feriale, sabato, festivo, notturno.
  // Il rosso dei festivi richiama quello delle domeniche sul calendario.
  // Tutti hanno contrasto di almeno 4.5:1 con il bianco (WCAG AA).
  static const weekday = blue;
  static const saturday = Color(0xFF28635E);
  static const holiday = Color(0xFF9C3835);
  static const night = Color(0xFF524878);
  static const success = Color(0xFF316B54);
}

ThemeData buildJivaioTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: JivaioColors.blue,
    primary: JivaioColors.blue,
    secondary: JivaioColors.navy,
    surface: JivaioColors.surface,
    error: JivaioColors.danger,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: JivaioColors.page,
    fontFamily: 'Roboto',
    fontFamilyFallback: const ['NotoSansArabic'],
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
        fontSize: 34,
        height: 1.12,
        fontWeight: FontWeight.w800,
        color: JivaioColors.navy,
      ),
      headlineSmall: TextStyle(
        fontSize: 27,
        height: 1.16,
        fontWeight: FontWeight.w800,
        color: JivaioColors.navy,
      ),
      titleLarge: TextStyle(
        fontSize: 21,
        height: 1.2,
        fontWeight: FontWeight.w800,
        color: JivaioColors.navy,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        height: 1.25,
        fontWeight: FontWeight.w700,
        color: JivaioColors.navy,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        height: 1.45,
        color: JivaioColors.text,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 1.45,
        color: JivaioColors.secondary,
      ),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: JivaioColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: const TextStyle(color: JivaioColors.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: JivaioColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: JivaioColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: JivaioColors.blue, width: 1.5),
      ),
    ),
    cardTheme: CardThemeData(
      color: JivaioColors.surface,
      elevation: 1,
      shadowColor: const Color(0x0C182B4D),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: JivaioColors.border),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: JivaioColors.blue,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: JivaioColors.navy,
        minimumSize: const Size(48, 48),
        side: const BorderSide(color: JivaioColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: JivaioColors.border,
      thickness: 1,
      space: 1,
    ),
  );
}
