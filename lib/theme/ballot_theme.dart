import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// BallotGuard design system — extracted from the Figma-accurate HTML designs in
/// `designs/`. All colors, typography, spacing, radius and reusable components
/// live here so every screen shares an identical design language.
///
/// Color tokens are Material 3-style with light/dark variants:
///   * background / on-background   — canvas & surface
///   * primary / on-primary         — brand (#002547 light, #ABC8F4 dark)
///   * secondary / on-secondary     — accent green
///   * tertiary / on-tertiary       — accent orange
///   * error / on-error             — destructive red
///   * surface / on-surface         — cards, elevated containers
///   * surface-variant / on-surface-variant — muted text on surfaces
///   * outline / outline-variant    — borders
library ballot_theme;

// =============================================================================
// Color tokens (Material 3 custom — BallotGuard brand)
// =============================================================================

class _Colors {
  _Colors._();

  // ---- Light mode ----
  static const Color lightPrimary = Color(0xFF002547);
  static const Color lightOnPrimary = Color(0xFFFFFFFF);
  static const Color lightPrimaryContainer = Color(0xFF1B3B5F);
  static const Color lightOnPrimaryContainer = Color(0xFFD3E4FF);
  static const Color lightSecondary = Color(0xFF3B6750);
  static const Color lightOnSecondary = Color(0xFFFFFFFF);
  static const Color lightSecondaryContainer = Color(0xFFBDEED0);
  static const Color lightOnSecondaryContainer = Color(0xFF073824);
  static const Color lightTertiary = Color(0xFF763300);
  static const Color lightOnTertiary = Color(0xFFFFFFFF);
  static const Color lightTertiaryContainer = Color(0xFFFFDBCA);
  static const Color lightOnTertiaryContainer = Color(0xFF331200);
  static const Color lightError = Color(0xFFB91C1C);
  static const Color lightOnError = Color(0xFFFFFFFF);
  static const Color lightErrorContainer = Color(0xFFFFDAD6);
  static const Color lightOnErrorContainer = Color(0xFF93000B);
  static const Color lightBackground = Color(0xFFF8F9FF);
  static const Color lightOnBackground = Color(0xFF0D1C2E);
  static const Color lightSurface = Color(0xFFF8F9FF);
  static const Color lightSurfaceDim = Color(0xFFCCDBF3);
  static const Color lightSurfaceBright = Color(0xFFF8F9FF);
  static const Color lightSurfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color lightSurfaceContainerLow = Color(0xFFEFF4FF);
  static const Color lightSurfaceContainer = Color(0xFFE6EEFF);
  static const Color lightSurfaceContainerHigh = Color(0xFFDCE9FF);
  static const Color lightSurfaceContainerHighest = Color(0xFFD5E3FC);
  static const Color lightOnSurface = Color(0xFF0D1C2E);
  static const Color lightSurfaceVariant = Color(0xFFDFE2EB);
  static const Color lightOnSurfaceVariant = Color(0xFF43474E);
  static const Color lightOutline = Color(0xFF73777F);
  static const Color lightOutlineVariant = Color(0xFFC3C6CF);
  static const Color lightInverseSurface = Color(0xFF233144);
  static const Color lightInverseOnSurface = Color(0xFFEAF1FF);
  static const Color lightInversePrimary = Color(0xFFABC8F4);

  // ---- Dark mode ----
  static const Color darkPrimary = Color(0xFFABC8F4);
  static const Color darkOnPrimary = Color(0xFF0F3155);
  static const Color darkPrimaryContainer = Color(0xFF1B3B5F);
  static const Color darkOnPrimaryContainer = Color(0xFFD3E4FF);
  static const Color darkSecondary = Color(0xFFA2D1B5);
  static const Color darkOnSecondary = Color(0xFF073824);
  static const Color darkSecondaryContainer = Color(0xFF25513C);
  static const Color darkOnSecondaryContainer = Color(0xFFBDEED0);
  static const Color darkTertiary = Color(0xFFFFB68E);
  static const Color darkOnTertiary = Color(0xFF532200);
  static const Color darkTertiaryContainer = Color(0xFF622900);
  static const Color darkOnTertiaryContainer = Color(0xFFFFDBCA);
  static const Color darkError = Color(0xFFFFB4AB);
  static const Color darkOnError = Color(0xFF690005);
  static const Color darkErrorContainer = Color(0xFF93000B);
  static const Color darkOnErrorContainer = Color(0xFFFFDAD6);
  static const Color darkBackground = Color(0xFF051425);
  static const Color darkOnBackground = Color(0xFFD5E3FC);
  static const Color darkSurface = Color(0xFF051425);
  static const Color darkSurfaceDim = Color(0xFF051425);
  static const Color darkSurfaceBright = Color(0xFF2C3A4D);
  static const Color darkSurfaceContainerLowest = Color(0xFF010F20);
  static const Color darkSurfaceContainerLow = Color(0xFF0D1C2E);
  static const Color darkSurfaceContainer = Color(0xFF122032);
  static const Color darkSurfaceContainerHigh = Color(0xFF1D2B3D);
  static const Color darkSurfaceContainerHighest = Color(0xFF283648);
  static const Color darkOnSurface = Color(0xFFD5E3FC);
  static const Color darkSurfaceVariant = Color(0xFF43474E);
  static const Color darkOnSurfaceVariant = Color(0xFFC3C6CF);
  static const Color darkOutline = Color(0xFF8D9199);
  static const Color darkOutlineVariant = Color(0xFF43474E);
  static const Color darkInverseSurface = Color(0xFFD5E3FC);
  static const Color darkInverseOnSurface = Color(0xFF233144);
  static const Color darkInversePrimary = Color(0xFF426086);
}

/// Resolves light/dark color tokens against [ThemeData.brightness].
class BallotColors {
  final Color background;
  final Color onBackground;
  final Color surface;
  final Color onSurface;
  final Color surfaceDim;
  final Color surfaceBright;
  final Color surfaceContainerLowest;
  final Color surfaceContainerLow;
  final Color surfaceContainer;
  final Color surfaceContainerHigh;
  final Color surfaceContainerHighest;
  final Color onSurfaceVariant;
  final Color surfaceVariant;
  final Color outline;
  final Color outlineVariant;
  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  final Color secondary;
  final Color onSecondary;
  final Color secondaryContainer;
  final Color onSecondaryContainer;
  final Color tertiary;
  final Color onTertiary;
  final Color tertiaryContainer;
  final Color onTertiaryContainer;
  final Color error;
  final Color onError;
  final Color errorContainer;
  final Color onErrorContainer;
  final Color inverseSurface;
  final Color inverseOnSurface;
  final Color inversePrimary;

  BallotColors._({
    required this.background,
    required this.onBackground,
    required this.surface,
    required this.onSurface,
    required this.surfaceDim,
    required this.surfaceBright,
    required this.surfaceContainerLowest,
    required this.surfaceContainerLow,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.surfaceContainerHighest,
    required this.onSurfaceVariant,
    required this.surfaceVariant,
    required this.outline,
    required this.outlineVariant,
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.secondary,
    required this.onSecondary,
    required this.secondaryContainer,
    required this.onSecondaryContainer,
    required this.tertiary,
    required this.onTertiary,
    required this.tertiaryContainer,
    required this.onTertiaryContainer,
    required this.error,
    required this.onError,
    required this.errorContainer,
    required this.onErrorContainer,
    required this.inverseSurface,
    required this.inverseOnSurface,
    required this.inversePrimary,
  });

  BallotColors.light()
      : this._(
          background: _Colors.lightBackground,
          onBackground: _Colors.lightOnBackground,
          surface: _Colors.lightSurface,
          onSurface: _Colors.lightOnSurface,
          surfaceDim: _Colors.lightSurfaceDim,
          surfaceBright: _Colors.lightSurfaceBright,
          surfaceContainerLowest: _Colors.lightSurfaceContainerLowest,
          surfaceContainerLow: _Colors.lightSurfaceContainerLow,
          surfaceContainer: _Colors.lightSurfaceContainer,
          surfaceContainerHigh: _Colors.lightSurfaceContainerHigh,
          surfaceContainerHighest: _Colors.lightSurfaceContainerHighest,
          onSurfaceVariant: _Colors.lightOnSurfaceVariant,
          surfaceVariant: _Colors.lightSurfaceVariant,
          outline: _Colors.lightOutline,
          outlineVariant: _Colors.lightOutlineVariant,
          primary: _Colors.lightPrimary,
          onPrimary: _Colors.lightOnPrimary,
          primaryContainer: _Colors.lightPrimaryContainer,
          onPrimaryContainer: _Colors.lightOnPrimaryContainer,
          secondary: _Colors.lightSecondary,
          onSecondary: _Colors.lightOnSecondary,
          secondaryContainer: _Colors.lightSecondaryContainer,
          onSecondaryContainer: _Colors.lightOnSecondaryContainer,
          tertiary: _Colors.lightTertiary,
          onTertiary: _Colors.lightOnTertiary,
          tertiaryContainer: _Colors.lightTertiaryContainer,
          onTertiaryContainer: _Colors.lightOnTertiaryContainer,
          error: _Colors.lightError,
          onError: _Colors.lightOnError,
          errorContainer: _Colors.lightErrorContainer,
          onErrorContainer: _Colors.lightOnErrorContainer,
          inverseSurface: _Colors.lightInverseSurface,
          inverseOnSurface: _Colors.lightInverseOnSurface,
          inversePrimary: _Colors.lightInversePrimary,
        );

  BallotColors.dark()
      : this._(
          background: _Colors.darkBackground,
          onBackground: _Colors.darkOnBackground,
          surface: _Colors.darkSurface,
          onSurface: _Colors.darkOnSurface,
          surfaceDim: _Colors.darkSurfaceDim,
          surfaceBright: _Colors.darkSurfaceBright,
          surfaceContainerLowest: _Colors.darkSurfaceContainerLowest,
          surfaceContainerLow: _Colors.darkSurfaceContainerLow,
          surfaceContainer: _Colors.darkSurfaceContainer,
          surfaceContainerHigh: _Colors.darkSurfaceContainerHigh,
          surfaceContainerHighest: _Colors.darkSurfaceContainerHighest,
          onSurfaceVariant: _Colors.darkOnSurfaceVariant,
          surfaceVariant: _Colors.darkSurfaceVariant,
          outline: _Colors.darkOutline,
          outlineVariant: _Colors.darkOutlineVariant,
          primary: _Colors.darkPrimary,
          onPrimary: _Colors.darkOnPrimary,
          primaryContainer: _Colors.darkPrimaryContainer,
          onPrimaryContainer: _Colors.darkOnPrimaryContainer,
          secondary: _Colors.darkSecondary,
          onSecondary: _Colors.darkOnSecondary,
          secondaryContainer: _Colors.darkSecondaryContainer,
          onSecondaryContainer: _Colors.darkOnSecondaryContainer,
          tertiary: _Colors.darkTertiary,
          onTertiary: _Colors.darkOnTertiary,
          tertiaryContainer: _Colors.darkTertiaryContainer,
          onTertiaryContainer: _Colors.darkOnTertiaryContainer,
          error: _Colors.darkError,
          onError: _Colors.darkOnError,
          errorContainer: _Colors.darkErrorContainer,
          onErrorContainer: _Colors.darkOnErrorContainer,
          inverseSurface: _Colors.darkInverseSurface,
          inverseOnSurface: _Colors.darkInverseOnSurface,
          inversePrimary: _Colors.darkInversePrimary,
        );
}

// =============================================================================
// Typography tokens
// =============================================================================

class BallotTextTheme {
  final TextStyle displayLg;
  final TextStyle displayLgMobile;
  final TextStyle headlineLg;
  final TextStyle headlineMd;
  final TextStyle titleLg;
  final TextStyle titleMd;
  final TextStyle bodyLg;
  final TextStyle bodyMd;
  final TextStyle bodySm;
  final TextStyle labelLg;
  final TextStyle labelMd;
  final TextStyle labelSm;
  final TextStyle monoLg;
  final TextStyle monoMd;
  final TextStyle monoSm;

  const BallotTextTheme({
    required this.displayLg,
    required this.displayLgMobile,
    required this.headlineLg,
    required this.headlineMd,
    required this.titleLg,
    required this.titleMd,
    required this.bodyLg,
    required this.bodyMd,
    required this.bodySm,
    required this.labelLg,
    required this.labelMd,
    required this.labelSm,
    required this.monoLg,
    required this.monoMd,
    required this.monoSm,
  });

  static BallotTextTheme of(BuildContext context, Color color) {
    final base = Theme.of(context).textTheme;
    return BallotTextTheme(
      displayLg: GoogleFonts.archivo(
        fontSize: 40,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        height: 44 / 40,
        color: color,
      ),
      displayLgMobile: GoogleFonts.archivo(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        height: 36 / 32,
        color: color,
      ),
      headlineLg: GoogleFonts.archivo(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
        height: 34 / 28,
        color: color,
      ),
      headlineMd: GoogleFonts.archivo(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.15,
        height: 28 / 22,
        color: color,
      ),
      titleLg: GoogleFonts.archivo(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        height: 24 / 18,
        color: color,
      ),
      titleMd: GoogleFonts.archivo(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        height: 20 / 15,
        color: color,
      ),
      bodyLg: GoogleFonts.lato(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        height: 24 / 16,
        color: color,
      ),
      bodyMd: GoogleFonts.lato(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.1,
        height: 20 / 14,
        color: color,
      ),
      bodySm: GoogleFonts.lato(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.2,
        height: 16 / 12,
        color: color,
      ),
      labelLg: GoogleFonts.lato(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.25,
        height: 20 / 14,
        color: color,
      ),
      labelMd: GoogleFonts.lato(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.3,
        height: 16 / 12,
        color: color,
      ),
      labelSm: GoogleFonts.lato(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
        height: 14 / 11,
        color: color,
      ),
      monoLg: GoogleFonts.sourceCodePro(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
        height: 28 / 24,
        color: color,
      ),
      monoMd: GoogleFonts.sourceCodePro(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
        height: 20 / 14,
        color: color,
      ),
      monoSm: GoogleFonts.sourceCodePro(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
        height: 16 / 12,
        color: color,
      ),
    );
  }
}

// =============================================================================
// Spacing & radius tokens
// =============================================================================

class BallotSpace {
  const BallotSpace._();
  static const double gutterXs = 4;
  static const double gutterSm = 8;
  static const double gutterMd = 12;
  static const double gutterLg = 16;
  static const double gutterXl = 24;
  static const double section = 24;
  static const double pageMargin = 16;
}

class BallotRadius {
  const BallotRadius._();
  static const double sm = 4;
  static const double default_ = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double full = double.infinity;
}

// =============================================================================
// ThemeData builders
// =============================================================================

/// Light ThemeData matching the BallotGuard design system.
ThemeData ballotLightTheme() {
  final colors = BallotColors.light();
  final text = BallotTextTheme.of(
    null as BuildContext,
    colors.onSurface,
  ); // placeholder; screens override via BallotTextTheme.of(context, ...)
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: colors.background,
    colorScheme: ColorScheme.light(
      background: colors.background,
      onBackground: colors.onBackground,
      surface: colors.surface,
      onSurface: colors.onSurface,
      primary: colors.primary,
      onPrimary: colors.onPrimary,
      secondary: colors.secondary,
      onSecondary: colors.onSecondary,
      tertiary: colors.tertiary,
      onTertiary: colors.onTertiary,
      error: colors.error,
      onError: colors.onError,
      outline: colors.outline,
    ),
    fontFamily: 'Lato',
    textTheme: TextTheme(
      displayLarge: GoogleFonts.archivo(
        fontSize: 40,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        height: 44 / 40,
        color: colors.onSurface,
      ),
      headlineLarge: GoogleFonts.archivo(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
        height: 34 / 28,
        color: colors.onSurface,
      ),
      titleLarge: GoogleFonts.archivo(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
      ),
      titleMedium: GoogleFonts.archivo(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        height: 20 / 15,
        color: colors.onSurface,
      ),
      bodyLarge: GoogleFonts.lato(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 24 / 16,
        color: colors.onSurface,
      ),
      bodyMedium: GoogleFonts.lato(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.1,
        height: 20 / 14,
        color: colors.onSurface,
      ),
      bodySmall: GoogleFonts.lato(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.2,
        height: 16 / 12,
        color: colors.onSurfaceVariant,
      ),
      labelLarge: GoogleFonts.lato(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.25,
        height: 20 / 14,
        color: colors.onSurface,
      ),
      labelMedium: GoogleFonts.lato(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.3,
        height: 16 / 12,
        color: colors.onSurface,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        minimumSize: const Size(double.infinity, 52),
        padding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterLg, vertical: BallotSpace.gutterMd),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BallotRadius.xl)),
        textStyle: GoogleFonts.lato(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          color: colors.onPrimary,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.primary,
        side: BorderSide(color: colors.outlineVariant, width: 1),
        minimumSize: const Size(double.infinity, 52),
        padding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterLg, vertical: BallotSpace.gutterMd),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BallotRadius.xl)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(BallotRadius.md),
        borderSide: BorderSide(color: colors.outlineVariant, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(BallotRadius.md),
        borderSide: BorderSide(color: colors.outlineVariant, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(BallotRadius.md),
        borderSide: BorderSide(color: colors.primary, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: BallotSpace.gutterMd,
        vertical: BallotSpace.gutterSm,
      ),
      hintStyle: GoogleFonts.lato(
        fontSize: 14,
        color: colors.onSurfaceVariant,
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: MaterialStateProperty.resolveWith((states) {
        if (states.contains(MaterialState.disabled)) {
          return colors.surfaceVariant;
        }
        return colors.surface;
      }),
      thumbColor: MaterialStateProperty.resolveWith((states) {
        if (states.contains(MaterialState.selected)) {
          return colors.secondary;
        }
        if (states.contains(MaterialState.disabled)) {
          return colors.onSurfaceVariant;
        }
        return colors.surfaceContainerLowest;
      }),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: GoogleFonts.archivo(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
      ),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      type: BottomNavigationBarType.fixed,
      elevation: 0,
    ),
    cardTheme: CardTheme(
      color: colors.surfaceContainerLowest,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BallotRadius.md),
        side: BorderSide(color: colors.outlineVariant, width: 1),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: colors.outlineVariant,
      thickness: 1,
    ),
  );
}

/// Dark ThemeData matching the BallotGuard design system.
ThemeData ballotDarkTheme() {
  final colors = BallotColors.dark();
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: colors.background,
    colorScheme: ColorScheme.dark(
      background: colors.background,
      onBackground: colors.onBackground,
      surface: colors.surface,
      onSurface: colors.onSurface,
      primary: colors.primary,
      onPrimary: colors.onPrimary,
      secondary: colors.secondary,
      onSecondary: colors.onSecondary,
      tertiary: colors.tertiary,
      onTertiary: colors.onTertiary,
      error: colors.error,
      onError: colors.onError,
      outline: colors.outline,
    ),
    fontFamily: 'Lato',
    textTheme: TextTheme(
      displayLarge: GoogleFonts.archivo(
        fontSize: 40,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        height: 44 / 40,
        color: colors.onSurface,
      ),
      headlineLarge: GoogleFonts.archivo(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
        height: 34 / 28,
        color: colors.onSurface,
      ),
      titleLarge: GoogleFonts.archivo(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
      ),
      titleMedium: GoogleFonts.archivo(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        height: 20 / 15,
        color: colors.onSurface,
      ),
      bodyLarge: GoogleFonts.lato(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 24 / 16,
        color: colors.onSurface,
      ),
      bodyMedium: GoogleFonts.lato(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.1,
        height: 20 / 14,
        color: colors.onSurface,
      ),
      bodySmall: GoogleFonts.lato(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.2,
        height: 16 / 12,
        color: colors.onSurfaceVariant,
      ),
      labelLarge: GoogleFonts.lato(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.25,
        height: 20 / 14,
        color: colors.onSurface,
      ),
      labelMedium: GoogleFonts.lato(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.3,
        height: 16 / 12,
        color: colors.onSurface,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        minimumSize: const Size(double.infinity, 52),
        padding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterLg, vertical: BallotSpace.gutterMd),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BallotRadius.xl)),
        textStyle: GoogleFonts.lato(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          color: colors.onPrimary,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.primary,
        side: BorderSide(color: colors.outlineVariant, width: 1),
        minimumSize: const Size(double.infinity, 52),
        padding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterLg, vertical: BallotSpace.gutterMd),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BallotRadius.xl)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(BallotRadius.md),
        borderSide: BorderSide(color: colors.outlineVariant, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(BallotRadius.md),
        borderSide: BorderSide(color: colors.outlineVariant, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(BallotRadius.md),
        borderSide: BorderSide(color: colors.primary, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: BallotSpace.gutterMd,
        vertical: BallotSpace.gutterSm,
      ),
      hintStyle: GoogleFonts.lato(
        fontSize: 14,
        color: colors.onSurfaceVariant,
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: MaterialStateProperty.resolveWith((states) {
        if (states.contains(MaterialState.disabled)) {
          return colors.surfaceVariant;
        }
        return colors.surface;
      }),
      thumbColor: MaterialStateProperty.resolveWith((states) {
        if (states.contains(MaterialState.selected)) {
          return colors.secondary;
        }
        if (states.contains(MaterialState.disabled)) {
          return colors.onSurfaceVariant;
        }
        return colors.surfaceContainerLowest;
      }),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: GoogleFonts.archivo(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
      ),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      type: BottomNavigationBarType.fixed,
      elevation: 0,
    ),
    cardTheme: CardTheme(
      color: colors.surfaceContainerLowest,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BallotRadius.md),
        side: BorderSide(color: colors.outlineVariant, width: 1),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: colors.outlineVariant,
      thickness: 1,
    ),
  );
}

/// Convenience: resolve BallotColors from BuildContext brightness.
BallotColors ballotColorsOf(BuildContext context) {
  final brightness = Theme.of(context).brightness;
  return brightness == Brightness.light ? BallotColors.light() : BallotColors.dark();
}

/// Convenience: resolve BallotTextTheme from BuildContext + color.
BallotTextTheme ballotTextOf(BuildContext context, Color color) {
  return BallotTextTheme.of(context, color);
}

/// Material Icons replacement using Material Symbols Outlined (matches designs).
class BallotIcon {
  const BallotIcon._();
  static const IconData shieldLock = IconData(0xe563, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData call = IconData(0xe0b0, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData callEnd = IconData(0xe0b0, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData videocam = IconData(0xe052, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData videocamOff = IconData(0xe053, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData mic = IconData(0xe02f, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData micOff = IconData(0xe030, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData volumeUp = IconData(0xe050, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData fingerprint = IconData(0xe4a5, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData deleteForever = IconData(0xe92b, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData backspace = IconData(0xe15c, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData arrowBack = IconData(0xe5c0, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData editSquare = IconData(0xe1c2, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData photoCamera = IconData(0xe3af, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData send = IconData(0xe147, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData close = IconData(0xe5cd, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData verifiedUser = IconData(0xe8f0, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData radar = IconData(0xe571, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData satelliteAlt = IconData(0xe13f, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData myLocation = IconData(0xe557, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData whereToVote = IconData(0xe73e, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData emergencyShare = IconData(0xe950, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData emergencyShareSharp = IconData(0xe950, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData lock = IconData(0xe897, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData calculate = IconData(0xe879, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData verified = IconData(0xe8f0, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData key = IconData(0xe8c0, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData frontHand = IconData(0xe878, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData graphicEq = IconData(0xe91b, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData ringVolume = IconData(0xe032, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData chevronRight = IconData(0xe574, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData personAdd = IconData(0xe7fe, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData adminPanelSettings = IconData(0xe8b3, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData settings = IconData(0xe8b3, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData chat = IconData(0xe0b7, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData timer = IconData(0xe425, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData verify = IconData(0xe8f0, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData pending = IconData(0xe91b, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData hub = IconData(0xe8d2, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData refresh = IconData(0xe5d5, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData home = IconData(0xe80a, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData devices = IconData(0xe1b2, fontFamily: 'MaterialSymbolsOutlined');
  static const IconData noPhotography = IconData(0xe411, fontFamily: 'MaterialSymbolsOutlined');
}
