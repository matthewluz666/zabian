import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ZabianTheme {
  ZabianTheme._();

  // ─── Color Palette ──────────────────────────────────────────────────
  static const Color spaceBlack = Color(0xFF0A0A0A);
  static const Color spaceDeep = Color(0xFF0D0D1A);
  static const Color spaceCard = Color(0xFF111127);
  static const Color nebulaPurple = Color(0xFF9D4EDD);
  static const Color nebulaLight = Color(0xFFC77DFF);
  static const Color nebulaDim = Color(0xFF6B21C8);
  static const Color cosmicCyan = Color(0xFF00F0FF);
  static const Color cosmicDim = Color(0xFF00B8C8);
  static const Color starWhite = Color(0xFFF0F0FF);
  static const Color starFaint = Color(0x26F0F0FF);
  static const Color errorRed = Color(0xFFFF4466);

  // ─── Gradients ──────────────────────────────────────────────────────
  static const LinearGradient nebulaGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [nebulaPurple, nebulaDim],
  );

  static const LinearGradient cyanGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [cosmicCyan, cosmicDim],
  );

  static LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Colors.white.withOpacity(0.06),
      Colors.white.withOpacity(0.02),
    ],
  );

  // ─── Glass Surface ──────────────────────────────────────────────────
  static Color get glassSurface => Colors.white.withOpacity(0.06);
  static Color get glassBorder => Colors.white.withOpacity(0.10);

  // ─── Shorthand text styles ───────────────────────────────────────────
  static TextStyle get titleStyle => const TextStyle(
        fontFamily: 'SpaceGrotesk',
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: starWhite,
        letterSpacing: 2,
      );

  static TextStyle get bodyStyle => const TextStyle(
        fontFamily: 'SpaceGrotesk',
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: starWhite,
        height: 1.5,
      );

  static TextStyle get captionStyle => TextStyle(
        fontFamily: 'SpaceGrotesk',
        fontSize: 11,
        fontWeight: FontWeight.w400,
        color: Colors.white.withOpacity(0.45),
        letterSpacing: 0.2,
      );

  // ─── Glass Decoration ───────────────────────────────────────────────
  static BoxDecoration glassCard({
    Color? borderColor,
    double borderWidth = 1.0,
    double borderRadius = 16,
    List<Color>? gradientColors,
  }) =>
      BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors ??
              [
                Colors.white.withOpacity(0.07),
                Colors.white.withOpacity(0.02),
              ],
        ),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ?? Colors.white.withOpacity(0.09),
          width: borderWidth,
        ),
      );

  static BoxDecoration nebulaCard({double borderRadius = 16}) => glassCard(
        borderColor: nebulaPurple.withOpacity(0.25),
        gradientColors: [
          nebulaPurple.withOpacity(0.12),
          nebulaPurple.withOpacity(0.03),
        ],
        borderRadius: borderRadius,
      );

  static BoxDecoration cyanCard({double borderRadius = 16}) => glassCard(
        borderColor: cosmicCyan.withOpacity(0.25),
        gradientColors: [
          cosmicCyan.withOpacity(0.08),
          cosmicCyan.withOpacity(0.02),
        ],
        borderRadius: borderRadius,
      );

  // ─── Text Styles ────────────────────────────────────────────────────
  static TextStyle get displayLarge => const TextStyle(
        fontFamily: 'SpaceGrotesk',
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: starWhite,
        letterSpacing: -0.5,
      );

  static TextStyle get displayMedium => const TextStyle(
        fontFamily: 'SpaceGrotesk',
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: starWhite,
      );

  static TextStyle get titleLarge => const TextStyle(
        fontFamily: 'SpaceGrotesk',
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: starWhite,
      );

  static TextStyle get bodyMedium => const TextStyle(
        fontFamily: 'SpaceGrotesk',
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: starWhite,
        height: 1.5,
      );

  static TextStyle get mono => const TextStyle(
        fontFamily: 'JetBrainsMono',
        fontSize: 11,
        fontWeight: FontWeight.w400,
        color: starWhite,
        letterSpacing: 0.5,
      );

  static TextStyle get monoSmall => const TextStyle(
        fontFamily: 'JetBrainsMono',
        fontSize: 9,
        fontWeight: FontWeight.w400,
        color: starWhite,
        letterSpacing: 0.8,
      );

  static TextStyle get label => const TextStyle(
        fontFamily: 'SpaceGrotesk',
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: starWhite,
        letterSpacing: 0.1,
      );

  // ─── MaterialTheme ──────────────────────────────────────────────────
  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: spaceBlack,
        colorScheme: const ColorScheme.dark(
          primary: nebulaPurple,
          secondary: cosmicCyan,
          surface: spaceDeep,
          background: spaceBlack,
          error: errorRed,
        ),
        textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: IconThemeData(color: starWhite),
          titleTextStyle: TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: starWhite,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white.withOpacity(0.05),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: nebulaPurple, width: 1.5),
          ),
          hintStyle: TextStyle(
            color: Colors.white.withOpacity(0.3),
            fontFamily: 'SpaceGrotesk',
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      );

  // ─── Shadow / Glow helpers ───────────────────────────────────────────
  static List<BoxShadow> nebulaGlow({double intensity = 1.0}) => [
        BoxShadow(
          color: nebulaPurple.withOpacity(0.35 * intensity),
          blurRadius: 20 * intensity,
          spreadRadius: 0,
        ),
        BoxShadow(
          color: nebulaPurple.withOpacity(0.12 * intensity),
          blurRadius: 50 * intensity,
          spreadRadius: 0,
        ),
      ];

  static List<BoxShadow> cyanGlow({double intensity = 1.0}) => [
        BoxShadow(
          color: cosmicCyan.withOpacity(0.35 * intensity),
          blurRadius: 20 * intensity,
        ),
      ];
}
