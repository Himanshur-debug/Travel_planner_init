import 'package:material_ui/material_ui.dart';

/// TravelGO 2.0 Editorial Design System & Theme Configuration.
class AppColors {
  static const Color primaryTeal = Color(0xFF0B6E75);
  static const Color primaryTealDark = Color(0xFF38B2AC);
  static const Color deepOcean = Color(0xFF073B42);
  static const Color sunsetCoral = Color(0xFFE86A33);
  static const Color amberSand = Color(0xFFE9A944);
  static const Color alpineSage = Color(0xFF2E8B57);
  static const Color crimsonAlert = Color(0xFFD64545);

  // Light palette
  static const Color lightBg = Color(0xFFF6F5F0);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE7E3DA);
  static const Color lightInk = Color(0xFF14212B);
  static const Color lightMuted = Color(0xFF5D6C78);

  // Dark palette
  static const Color darkBg = Color(0xFF0D131A);
  static const Color darkSurface = Color(0xFF151E28);
  static const Color darkSurfaceElevated = Color(0xFF1C2734);
  static const Color darkBorder = Color(0xFF263445);
  static const Color darkInk = Color(0xFFF2F5F8);
  static const Color darkMuted = Color(0xFF94A3B3);

  /// Harmonious editorial note card palette (indexed by colorIndex 0..5).
  static const List<Color> noteLightTints = <Color>[
    Color(0xFFE6F4F3), // Coastal Teal
    Color(0xFFFDF0E8), // Terracotta Blush
    Color(0xFFFBF4E1), // Sunlit Sand
    Color(0xFFEBF4EA), // Alpine Sage
    Color(0xFFF0ECFA), // Lavender Dusk
    Color(0xFFE9F2FB), // Sky Horizon
  ];

  static const List<Color> noteDarkTints = <Color>[
    Color(0xFF132A2E),
    Color(0xFF2D1E17),
    Color(0xFF2C2515),
    Color(0xFF17291A),
    Color(0xFF211C30),
    Color(0xFF152433),
  ];

  static const List<Color> noteAccents = <Color>[
    Color(0xFF0B6E75),
    Color(0xFFE86A33),
    Color(0xFFD69422),
    Color(0xFF2E8B57),
    Color(0xFF6B5CE7),
    Color(0xFF2B7CD3),
  ];

  static Color noteTint(int index, Brightness brightness) {
    final safeIdx = index.abs() % noteLightTints.length;
    return brightness == Brightness.dark
        ? noteDarkTints[safeIdx]
        : noteLightTints[safeIdx];
  }

  static Color noteAccent(int index) {
    final safeIdx = index.abs() % noteAccents.length;
    return noteAccents[safeIdx];
  }
}

class AppTheme {
  static ThemeData light() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.primaryTeal,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFD4EFEF),
      onPrimaryContainer: AppColors.deepOcean,
      secondary: AppColors.sunsetCoral,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFFCE4D8),
      onSecondaryContainer: Color(0xFF5A210B),
      tertiary: AppColors.amberSand,
      onTertiary: AppColors.lightInk,
      error: AppColors.crimsonAlert,
      onError: Colors.white,
      surface: AppColors.lightSurface,
      onSurface: AppColors.lightInk,
      surfaceContainerHighest: Color(0xFFECEAE2),
      onSurfaceVariant: AppColors.lightMuted,
      outline: AppColors.lightBorder,
      outlineVariant: Color(0xFFEDEAE2),
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBg: AppColors.lightBg,
      cardColor: AppColors.lightSurface,
      borderColor: AppColors.lightBorder,
      ink: AppColors.lightInk,
      muted: AppColors.lightMuted,
    );
  }

  static ThemeData dark() {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.primaryTealDark,
      onPrimary: Color(0xFF042524),
      primaryContainer: Color(0xFF103F43),
      onPrimaryContainer: Color(0xFFBDF2EE),
      secondary: Color(0xFFF28C5E),
      onSecondary: Color(0xFF2B1005),
      secondaryContainer: Color(0xFF472112),
      onSecondaryContainer: Color(0xFFFFDCCB),
      tertiary: AppColors.amberSand,
      onTertiary: Color(0xFF2A1D04),
      error: Color(0xFFF26C6C),
      onError: Color(0xFF2C0808),
      surface: AppColors.darkSurface,
      onSurface: AppColors.darkInk,
      surfaceContainerHighest: AppColors.darkSurfaceElevated,
      onSurfaceVariant: AppColors.darkMuted,
      outline: AppColors.darkBorder,
      outlineVariant: Color(0xFF1E2A38),
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBg: AppColors.darkBg,
      cardColor: AppColors.darkSurface,
      borderColor: AppColors.darkBorder,
      ink: AppColors.darkInk,
      muted: AppColors.darkMuted,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required Color scaffoldBg,
    required Color cardColor,
    required Color borderColor,
    required Color ink,
    required Color muted,
  }) {
    final textTheme = TextTheme(
      displaySmall: TextStyle(
        fontFamily: 'Ubuntu',
        fontSize: 30,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: ink,
      ),
      headlineMedium: TextStyle(
        fontFamily: 'Ubuntu',
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: ink,
      ),
      headlineSmall: TextStyle(
        fontFamily: 'Ubuntu',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: ink,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Ubuntu',
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      titleMedium: TextStyle(
        fontFamily: 'Ubuntu',
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      titleSmall: TextStyle(
        fontFamily: 'Ubuntu',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      bodyLarge: TextStyle(
        fontFamily: 'Ubuntu',
        fontSize: 15,
        height: 1.45,
        color: ink,
      ),
      bodyMedium: TextStyle(
        fontFamily: 'Ubuntu',
        fontSize: 14,
        height: 1.45,
        color: ink,
      ),
      bodySmall: TextStyle(
        fontFamily: 'Ubuntu',
        fontSize: 12,
        height: 1.4,
        color: muted,
      ),
      labelLarge: TextStyle(
        fontFamily: 'Ubuntu',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      labelMedium: TextStyle(
        fontFamily: 'Ubuntu',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: muted,
      ),
      labelSmall: TextStyle(
        fontFamily: 'Ubuntu',
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: muted,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Ubuntu',
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBg,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: borderColor),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: TextStyle(color: muted, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Ubuntu',
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.primary,
          side: BorderSide(color: borderColor),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Ubuntu',
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: cardColor,
        selectedColor: colorScheme.primary,
        checkmarkColor: colorScheme.onPrimary,
        side: BorderSide(color: borderColor),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        labelStyle: textTheme.labelMedium,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
            if (states.contains(WidgetState.selected)) {
              return colorScheme.primary;
            }
            return cardColor;
          }),
          foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
            if (states.contains(WidgetState.selected)) {
              return colorScheme.onPrimary;
            }
            return ink;
          }),
          side: WidgetStatePropertyAll<BorderSide>(
            BorderSide(color: borderColor),
          ),
          textStyle: const WidgetStatePropertyAll<TextStyle>(
            TextStyle(
              fontFamily: 'Ubuntu',
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }
}
