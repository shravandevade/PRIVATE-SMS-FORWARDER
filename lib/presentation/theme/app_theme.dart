import 'package:flutter/material.dart';
import '../../domain/models.dart';

/// Refined modern Material 3 design tokens inspired by Pixel / Nothing OS / fintech apps.
class AppColors {
  static const Color deepIndigo = Color(0xFF1E1B4B);
  static const Color indigoCore = Color(0xFF3730A3);
  static const Color indigoVivid = Color(0xFF4F46E5);
  static const Color electricBlue = Color(0xFF2563EB);
  static const Color skyGlow = Color(0xFF38BDF8);
  static const Color softViolet = Color(0xFF7C3AED);
  static const Color modernGreen = Color(0xFF10B981);
  static const Color softRed = Color(0xFFEF4444);
  static const Color amber = Color(0xFFF59E0B);

  static const Color lightCanvas = Color(0xFFF3F6FC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE3E8F4);

  static const Color darkCanvas = Color(0xFF070A12);
  static const Color darkSurface = Color(0xFF101624);
  static const Color darkSurfaceAlt = Color(0xFF172033);
  static const Color darkBorder = Color(0xFF1F2A40);
}

class AppTheme {
  static ThemeData light(DynamicColorsSnapshot? dynamicColors, {bool useDynamic = true}) {
    final seed = (useDynamic && dynamicColors?.available == true && dynamicColors?.primary != null)
        ? Color(dynamicColors!.primary!)
        : AppColors.indigoCore;
    final secondary = (useDynamic && dynamicColors?.available == true && dynamicColors?.tertiary != null)
        ? Color(dynamicColors!.tertiary!)
        : AppColors.softViolet;

    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
      primary: seed,
      secondary: AppColors.electricBlue,
      tertiary: secondary,
      error: AppColors.softRed,
      surface: AppColors.lightSurface,
    );

    return _buildTheme(scheme, AppColors.lightCanvas, AppColors.lightSurface, AppColors.lightBorder);
  }

  static ThemeData dark(DynamicColorsSnapshot? dynamicColors, {bool useDynamic = true}) {
    final seed = (useDynamic && dynamicColors?.available == true && dynamicColors?.primary != null)
        ? Color(dynamicColors!.primary!)
        : AppColors.indigoVivid;
    final secondary = (useDynamic && dynamicColors?.available == true && dynamicColors?.tertiary != null)
        ? Color(dynamicColors!.tertiary!)
        : const Color(0xFFA78BFA);

    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
      primary: seed,
      secondary: const Color(0xFF3B82F6),
      tertiary: secondary,
      error: const Color(0xFFF87171),
      surface: AppColors.darkSurface,
    );

    return _buildTheme(scheme, AppColors.darkCanvas, AppColors.darkSurface, AppColors.darkBorder);
  }

  static ThemeData _buildTheme(
    ColorScheme scheme,
    Color canvas,
    Color surface,
    Color border,
  ) {
    final isDark = scheme.brightness == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: canvas,
      appBarTheme: AppBarTheme(
        backgroundColor: canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: border, width: 1),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        height: 70,
        indicatorColor: scheme.primary.withValues(alpha: isDark ? 0.25 : 0.13),
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            color: selected ? (isDark ? Colors.white : scheme.primary) : scheme.onSurfaceVariant,
          );
        }),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.electricBlue,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? AppColors.darkSurfaceAlt : const Color(0xFFEDF1F8),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.secondary, width: 1.8),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, letterSpacing: -0.1),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          side: BorderSide(color: border, width: 1.2),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          side: WidgetStatePropertyAll(BorderSide(color: border)),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: border),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
    );
  }
}
