import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Paleta tomada 1:1 de src/index.css del proyecto web.
class AppColors {
  AppColors._();

  static const background = Color(0xFFFCF8F8);
  static const text = Color(0xFF381222);
  static const surface = Color(0xFFFFFAFB);

  static const wine = Color(0xFF691E3A); // primario (topline, botones, iconos)
  static const wineDeep = Color(0xFF651D39); // fondo sección cursos
  static const wineJoin = Color(0xFF6B1F3C); // bloque "Tu próximo paso"
  static const rose = Color(0xFFA73361); // acentos, <em>, kicker
  static const roseStrong = Color(0xFFB34E78);
  static const roseSticker = Color(0xFF9E3863);
  static const heading = Color(0xFF3D1126);

  /// Pastel de la guía de marca (#E8CFE3).
  static const pastel = Color(0xFFE8CFE3);

  static const muted = Color(0xFF7F6270);
  static const mutedAlt = Color(0xFF806873);
  static const mutedSoft = Color(0xFF967582);
  static const mutedLight = Color(0xFF9A7B87);
  static const navLink = Color(0xFF6E4557);
  static const border = Color(0xFFEADDE2);
  static const toplineText = Color(0xFFF8E5EF);

  // Tarjetas de curso
  static const cardRose = Color(0xFFF4DBE5);
  static const cardCream = Color(0xFFF3EBDF);
  static const cardWine = Color(0xFFB14B76);
  static const cardArrowBg = Color(0xFFF9E9EF);

  // Secciones
  static const shopBg = Color(0xFFF2E5E7);
  static const testimonialBg = Color(0xFFF1DCE5);
  static const pinkLight = Color(0xFFF4DCE5);
  static const pinkEm = Color(0xFFE6A5BF);
  static const pinkEmJoin = Color(0xFFEDB2CA);
  static const marqueeStar = Color(0xFFEFBED3);
  static const tabInactive = Color(0xFFC18EA5);
  static const tabBorder = Color(0xFF8D536E);
  static const tabActiveBorder = Color(0xFFF0BFD3);
  static const outlineLight = Color(0xFFAC718A);
  static const outlineLightText = Color(0xFFF4DCE6);

  static const backdrop = Color(0xAA2F0B1E);
  static const shadow = Color(0x354C1425);
  static const softShadow = Color(0x20481125);

  static const success = Color(0xFF2F7A55);
  static const successBg = Color(0xFFE6F2EC);
  static const errorBg = Color(0xFFFBE8EE);
}

class AppText {
  AppText._();

  /// En tests se pone en false para no descargar fuentes de red.
  static bool useGoogleFonts = true;

  /// 'Playfair Display' — títulos, precios y citas.
  static TextStyle serif({
    double size = 16,
    Color color = AppColors.heading,
    FontWeight weight = FontWeight.w500,
    FontStyle style = FontStyle.normal,
    double? height,
    double letterSpacingEm = 0,
  }) {
    final s = TextStyle(
      fontSize: size,
      color: color,
      fontWeight: weight,
      fontStyle: style,
      height: height,
      letterSpacing: letterSpacingEm * size,
    );
    return useGoogleFonts ? GoogleFonts.playfairDisplay(textStyle: s) : s.copyWith(fontFamily: 'serif');
  }

  /// 'DM Sans' — texto general.
  static TextStyle sans({
    double size = 14,
    Color color = AppColors.text,
    FontWeight weight = FontWeight.w400,
    double? height,
    double letterSpacingEm = 0,
  }) {
    final s = TextStyle(
      fontSize: size,
      color: color,
      fontWeight: weight,
      height: height,
      letterSpacing: letterSpacingEm * size,
    );
    return useGoogleFonts ? GoogleFonts.dmSans(textStyle: s) : s;
  }

  /// Equivalente a h1/h2 del CSS (letter-spacing: -.045em).
  static TextStyle display(double size, {Color color = AppColors.heading, double height = 1.02}) =>
      serif(size: size, color: color, height: height, letterSpacingEm: -0.045);

  /// `.section-kicker` / `.eyebrow`
  static TextStyle kicker({Color color = AppColors.rose}) =>
      sans(size: 10, color: color, weight: FontWeight.w600, letterSpacingEm: 0.16);
}

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.wine,
        primary: AppColors.wine,
        secondary: AppColors.rose,
        surface: AppColors.background,
      ),
      scaffoldBackgroundColor: AppColors.background,
    );
    return base.copyWith(
      textTheme: (AppText.useGoogleFonts ? GoogleFonts.dmSansTextTheme(base.textTheme) : base.textTheme).apply(
        bodyColor: AppColors.text,
        displayColor: AppColors.heading,
      ),
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.rose,
        selectionColor: Color(0x55A73361),
        selectionHandleColor: AppColors.rose,
      ),
      // Los widgets estándar (diálogos, menús, interruptores…) heredan la marca.
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        elevation: 0,
        shape: const RoundedRectangleBorder(),
        titleTextStyle: AppText.display(24, color: AppColors.wine),
        contentTextStyle: AppText.sans(size: 13, color: AppColors.mutedAlt, height: 1.6),
      ),
      cardTheme: const CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(side: BorderSide(color: AppColors.border)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.wine,
          shape: const RoundedRectangleBorder(),
          textStyle: AppText.sans(size: 11, weight: FontWeight.w500),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.wine,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 49),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          shape: const RoundedRectangleBorder(),
          textStyle: AppText.sans(size: 11, weight: FontWeight.w500),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: AppColors.wine,
        titleTextStyle: AppText.serif(size: 16, color: AppColors.wine),
        subtitleTextStyle: AppText.sans(size: 11, color: AppColors.mutedSoft),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.rose : AppColors.tabInactive),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.rose : Colors.transparent),
        side: const BorderSide(color: AppColors.rose, width: 1.2),
        shape: const RoundedRectangleBorder(),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.rose),
      dividerTheme: const DividerThemeData(color: AppColors.border, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        labelStyle: AppText.sans(size: 12, color: AppColors.mutedSoft),
        hintStyle: AppText.sans(size: 13, color: const Color(0xFFB99AA8)),
        border: const OutlineInputBorder(
            borderRadius: BorderRadius.zero, borderSide: BorderSide(color: AppColors.border)),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: AppColors.rose,
        inactiveTrackColor: AppColors.border,
        thumbColor: AppColors.wine,
        overlayColor: Color(0x22A73361),
        trackHeight: 2,
      ),
    );
  }
}

/// Breakpoints del CSS original.
class Breakpoints {
  static const mobile = 780.0;
  static const small = 450.0;

  static bool isMobile(BuildContext context) => MediaQuery.sizeOf(context).width <= mobile;
  static bool isSmall(BuildContext context) => MediaQuery.sizeOf(context).width <= small;
}

/// `clamp(min, vw%, max)` del CSS.
double clampVw(BuildContext context, double min, double vwPercent, double max) {
  final w = MediaQuery.sizeOf(context).width;
  return math.min(max, math.max(min, w * vwPercent / 100));
}

/// Padding horizontal de `5.4vw` usado en topline, navbar y footer.
/// Margen lateral de la página: el mismo que deja `SectionWrap` (ancho máx. 1180 px,
/// centrado), para que cabecera y pie queden alineados con el contenido.
double pagePadding(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  return (w - math.min(1180, w * 0.892)) / 2;
}
