import 'package:flutter/material.dart';

/// Tactical, high-security dark palette with high legibility and clear status colors
/// All colors reference the colorScheme for proper Material 3 theming and contrast.
class AppTheme {
  // ============================================================
  // Color Palette — Tactical Dark Theme
  // ============================================================

  // Background & Surfaces
  static const Color _bgDark = Color(0xFF0D1117); // Main app background
  static const Color _surface = Color(0xFF161B22); // Card/surface color
  static const Color _surfaceElevated = Color(0xFF21262D); // Elevated surface (cards, buttons)
  static const Color _surfaceBorder = Color(0xFF30363D); // Borders, dividers

  // Primary Action Colors — Green signifies "verified safe" in election context
  static const Color _primary = Color(0xFF2EA043); // Primary action, verified status
  static const Color _primaryLight = Color(0xFF3FB950); // Hover/active shade
  static const Color _primaryDark = Color(0xFF238636); // Pressed/disabled shade

  // Accent & Warning — Cyan for secure signals, amber for warnings
  static const Color _accentCyan = Color(0xFF58A6FF); // Secure communication, active state
  static const Color _warning = Color(0xFFD29922); // Warnings, active features
  static const Color _danger = Color(0xFFF85149); // Duress, panic, disabled/blocked

  // Purple/Amethyst for cryptography/encrypted indicators
  static const Color _purpleEncrypted = Color(0xFFA371F7);

  // Text Theming — High-legibility against dark surfaces
  static const Color _textPrimary = Color(0xFFF0F6FC); // Primary text (on dark surfaces)
  static const Color _textSecondary = Color(0xFF8B949E); // Secondary text, muted actions
  static const Color _textMuted = Color(0xFF6E7681); // tertiary text, disabled state

  // ============================================================
  // Derived Color Scheme — Material 3 ColorScheme
  // ============================================================

  /// The complete Material 3 color scheme for this application.
  /// All Widgets should reference Theme.of(context).colorScheme.* rather than
  /// hardcoded AppTheme colors, except where explicit tactical coloring is required.
  static ColorScheme get colorScheme {
    return ColorScheme.dark(
      // Primary is green = "verified/safe" in election monitoring context
      primary: _primary,
      onPrimary: Colors.white, // Contrast against primary
      // Secondary is cyan = "secure signal"
      secondary: _accentCyan,
      onSecondary: Colors.white, // Contrast against secondary
      // Surface = card backgrounds
      surface: _surface,
      onSurface: _textPrimary, // Text on surfaces
      // Error = red = danger/panic
      error: _danger,
      onError: Colors.white, // Contrast against error
      // Background = main app background
      background: _bgDark,
      onBackground: _textPrimary, // Text on main background
    );
  }

  // ============================================================
  // Static Color Accessors — For explicit tactical coloring
  // ============================================================

  // Background & Surfaces
  static const Color background = _bgDark;
  static const Color surface = _surface;
  static const Color surfaceElevated = _surfaceElevated;
  static const Color surfaceBorder = _surfaceBorder;

  // Primary Action Colors
  static const Color primary = _primary;
  static const Color primaryLight = _primaryLight;
  static const Color primaryDark = _primaryDark;

  // Accent & Warning
  static const Color accentCyan = _accentCyan;
  static const Color warning = _warning;
  static const Color danger = _danger;
  static const Color purpleEncrypted = _purpleEncrypted;

  // Text Colors
  static const Color textPrimary = _textPrimary;
  static const Color textSecondary = _textSecondary;
  static const Color textMuted = _textMuted;

  // ============================================================
  // Geometric Constants — Consistent sizing across UI
  // ============================================================

  // Border radii — standardized across cards, buttons, inputs
  static const double cardRadius = 12;          // Cards, containers
  static const double buttonRadius = 10;        // Elevated/outlined buttons
  static const double inputBorderRadius = 10;   // Text field borders
  static const double chipRadius = 20;          // Filter chips, choice chips
  static const double avatarRadius = 28;        // User avatars

  // Elevations — shadow depths
  static const double shadowSm = 2;
  static const double shadowMd = 4;
  static const double shadowLg = 8;
  static const double shadowXl = 12;

  // Motion & Animation durations
  static const Duration motionFast = Duration(milliseconds: 150);
  static const Duration motionNormal = Duration(milliseconds: 250);
  static const Duration motionSlow = Duration(milliseconds: 400);

  // Icon sizes used throughout the app
  static const double iconSm = 12;
  static const double iconMd = 16;
  static const double iconLg = 24;
  static const double iconXl = 32;
  static const double iconXXl = 48;

  // Padding/Margin constants — reusable spacing values
  static const EdgeInsetsGeometry paddingPage = EdgeInsets.all(20);
  static const EdgeInsetsGeometry paddingScreen = EdgeInsets.symmetric(horizontal: 20);
  static const EdgeInsetsGeometry paddingCard = EdgeInsets.all(16);
  static const EdgeInsetsGeometry paddingCardSmall = EdgeInsets.all(12);
  static const EdgeInsetsGeometry paddingSection = EdgeInsets.symmetric(horizontal: 16, vertical: 12);
  static const EdgeInsetsGeometry paddingButton = EdgeInsets.symmetric(horizontal: 20, vertical: 14);
  static const EdgeInsetsGeometry insetSm = EdgeInsets.symmetric(horizontal: 8, vertical: 4);
  static const EdgeInsetsGeometry insetMd = EdgeInsets.symmetric(horizontal: 12, vertical: 8);
  static const EdgeInsetsGeometry insetLg = EdgeInsets.symmetric(horizontal: 16, vertical: 12);

  // ============================================================
  // ThemeData — Material 3 Dark Theme Construction
  // ============================================================

  /// The complete dark ThemeData for ElectGuard, fully Material 3 compliant.
  /// Uses the colorScheme above for all themable properties.
  static ThemeData get darkTheme => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: background,
    primaryColor: primary,
    colorScheme: colorScheme,
    // AppBar theme — consistent across all screens
    appBarTheme: const AppBarTheme(
      backgroundColor: surface,
      foregroundColor: textPrimary,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.5,
      ),
    ),
    // Bottom Navigation Bar — fixed type for admin + exit node tabs
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: surface,
      selectedItemColor: accentCyan,
      unselectedItemColor: textMuted,
      type: BottomNavigationBarType.fixed,
      elevation: 8,
      unselectedLabelStyle: TextStyle(fontSize: 10),
      selectedLabelStyle: TextStyle(fontSize: 11),
    ),
    // Card theme — consistent elevation and rounding
    cardTheme: CardThemeData(
      color: surface,
      elevation: shadowMd,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cardRadius),
        side: BorderSide(color: surfaceBorder, width: 1),
      ),
    ),
    // Divider theme — subtle separation
    dividerTheme: const DividerThemeData(
      color: surfaceBorder,
      thickness: 1,
    ),
    // Elevated Button theme — primary actions
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: shadowSm,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
        ),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      ),
    ),
    // Outlined Button theme — secondary actions
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: accentCyan,
        side: const BorderSide(color: surfaceBorder),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
        ),
      ),
    ),
    // Input decoration theme — forms, search, entries
    inputDecorationTheme: InputDecorationTheme(
      // Base filled background matches elevated surface
      filled: true,
      fillColor: surfaceElevated,
      hintStyle: const TextStyle(color: textMuted, fontSize: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(inputBorderRadius),
        borderSide: const BorderSide(color: surfaceBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(inputBorderRadius),
        borderSide: const BorderSide(color: surfaceBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(inputBorderRadius),
        borderSide: BorderSide(color: accentCyan, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(inputBorderRadius),
        borderSide: const BorderSide(color: danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(inputBorderRadius),
        borderSide: BorderSide(color: accentCyan, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
    // ============================================================
    // Additional Material 3 Theme Data Extensions
    // ============================================================

    // Chip theme — choice chips, filter chips
    chipTheme: ChipThemeData(
      backgroundColor: surfaceElevated,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      selectedColor: primary.withValues(alpha: 0.35),
      checkmarkColor: primaryLight,
      disabledColor: surfaceElevated,
    ),

    // DividerTheme already set above, but can add here if needed

    // Progress indicator theme — spinners everywhere
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: accentCyan,
      circularTrackColor: surfaceElevated,
    ),

    // Radio theme if needed
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => accentCyan,
      ),
    ),

    // TabBar theme if tabbing is added later
    tabBarTheme: const TabBarThemeData(
      indicatorColor: accentCyan,
      labelColor: textPrimary,
      unselectedLabelColor: textSecondary,
    ),
  );
}
