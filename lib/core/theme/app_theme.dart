import 'package:flutter/material.dart';

/// MainStnd palette (Yellow Color Palettes reference image).
///
/// - Ink `#192230`: app background / app bar.
/// - Coal `#2c2f38`: cards / surfaces.
/// - Graphite `#3d474e`: secondary / muted accents.
/// - Amber `#ffcd00`: primary actions / highlights.
///
/// Minimal Material 3 theme (no new design-system architecture):
/// existing card/list, OutlineInputBorder, dialog/snackbar patterns stay,
/// only the seed colours change from deep-orange to this palette.
///
/// Page/shell backgrounds default to [AppColors.loginBackground]: every
/// Scaffold without an explicit override -- pushed screens, loading, empty
/// and error states -- paints the primary blue, so the background never
/// switches back to ink between screens. Cards, fields, dialogs and sheets
/// keep their own dark surfaces (components, not pages).
class AppColors {
  const AppColors._();

  static const ink = Color(0xFF192230);

  /// Slightly lighter dark navy used as the Login Screen foundation.
  /// Same family as [ink], comfortably dark but easier to read.
  static const loginBackground = Color(0xFF496791);

  /// Shared dark input fill used by Login/Signup/Profile/Add Bike.
  static const fieldFill = Color(0xFF344A63);
  static const coal = Color(0xFF2C2F38);
  static const graphite = Color(0xFF3D474E);
  static const amber = Color(0xFFFFCD00);
}

ThemeData buildMainStndTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.amber,
    onPrimary: AppColors.ink,
    secondary: Color(0xFF9AA3AB),
    onSecondary: AppColors.ink,
    surface: AppColors.coal,
    onSurface: Colors.white,
    surfaceContainerHighest: AppColors.graphite,
    error: Color(0xFFFF8A80),
    onError: AppColors.ink,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.loginBackground,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.loginBackground,
      foregroundColor: Colors.white,
    ),
    cardTheme: const CardThemeData(
      color: AppColors.coal,
      margin: EdgeInsets.zero,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.amber,
        foregroundColor: AppColors.ink,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.amber,
        foregroundColor: AppColors.ink,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(foregroundColor: AppColors.amber),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.amber,
      foregroundColor: AppColors.ink,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: AppColors.coal),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.graphite,
      contentTextStyle: TextStyle(color: Colors.white),
    ),
  );
}
