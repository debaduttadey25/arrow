import 'package:material_ui/material_ui.dart';

/// Brand and semantic colours shared across the app chrome.
abstract final class AppColors {
  static const Color bgDeep = Color(0xFF120D3A);
  static const Color background = bgDeep;
  static const Color surface = Color(0xFF221A62);
  static const Color surfaceHigh = Color(0xFF30268A);
  static const Color surfaceGlass = Color(0x24FFFFFF);
  static const Color borderGlass = Color(0x30FFFFFF);

  static const Color coral = Color(0xFFFF6B57);
  static const Color amber = Color(0xFFFFB23F);
  static const Color gold = Color(0xFFFFD166);
  static const Color mint = Color(0xFF2EE6A8);
  static const Color sky = Color(0xFF38BDF8);
  static const Color violet = Color(0xFFA78BFA);
  static const Color pink = Color(0xFFFF5D8F);
  static const Color danger = Color(0xFFFF5D6C);
  static const Color heart = Color(0xFFFF4D7D);
  static const Color heartEmpty = Color(0x40FFFFFF);

  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFCFC8FF);
  static const Color textMuted = Color(0xFF9C93DC);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFC24B), Color(0xFFFF8A3D), Color(0xFFFF6B57)],
  );

  static const LinearGradient mintGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF4DF0C0), Color(0xFF1FC9A0)],
  );

  static const LinearGradient premiumGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFE08A), Color(0xFFFFB23F), Color(0xFFFF7A59)],
  );

  static const LinearGradient violetGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF8B7BFF), Color(0xFF5B3FE0)],
  );
}

/// Text style helpers that apply the bundled variable fonts with explicit
/// axis values so every weight renders correctly on every Android version.
abstract final class AppText {
  static TextStyle display(
    double size, {
    double weight = 700,
    Color color = AppColors.textPrimary,
    double? height,
    double? letterSpacing,
    List<Shadow>? shadows,
  }) =>
      TextStyle(
        fontFamily: 'Fredoka',
        fontSize: size,
        fontWeight: _weight(weight),
        fontVariations: [FontVariation('wght', weight), FontVariation('wdth', 100)],
        color: color,
        height: height ?? 1.1,
        letterSpacing: letterSpacing,
        shadows: shadows,
      );

  static TextStyle body(
    double size, {
    double weight = 600,
    Color color = AppColors.textSecondary,
    double? height,
    FontStyle fontStyle = FontStyle.normal,
    TextDecoration? decoration,
  }) =>
      TextStyle(
        fontFamily: 'Nunito',
        fontSize: size,
        fontWeight: _weight(weight),
        fontVariations: [FontVariation('wght', weight)],
        color: color,
        height: height ?? 1.35,
        fontStyle: fontStyle,
        decoration: decoration,
      );

  static FontWeight _weight(double weight) {
    final index = ((weight / 100).round() - 1).clamp(0, 8);
    return FontWeight.values[index];
  }
}

abstract final class AppTheme {
  /// Backwards-compatible alias used by tooling/previews.
  static ThemeData light() => dark();

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: AppColors.amber,
      onPrimary: Color(0xFF2B1600),
      secondary: AppColors.mint,
      onSecondary: Color(0xFF00271C),
      tertiary: AppColors.violet,
      onTertiary: Color(0xFF1B0A52),
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      error: AppColors.danger,
      onError: Colors.white,
      surfaceContainerHighest: AppColors.surfaceHigh,
      outline: AppColors.borderGlass,
    );

    final textTheme = TextTheme(
      displayLarge: AppText.display(44),
      displayMedium: AppText.display(36),
      displaySmall: AppText.display(30),
      headlineLarge: AppText.display(28),
      headlineMedium: AppText.display(24),
      headlineSmall: AppText.display(20),
      titleLarge: AppText.display(18),
      titleMedium: AppText.display(16),
      titleSmall: AppText.display(14),
      bodyLarge: AppText.body(16, color: AppColors.textPrimary),
      bodyMedium: AppText.body(14),
      bodySmall: AppText.body(12, color: AppColors.textMuted),
      labelLarge: AppText.display(16),
      labelMedium: AppText.display(13, weight: 600),
      labelSmall: AppText.body(11, weight: 700, color: AppColors.textMuted),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      fontFamily: 'Nunito',
      scaffoldBackgroundColor: AppColors.bgDeep,
      canvasColor: AppColors.bgDeep,
      splashFactory: InkSparkle.splashFactory,
      textTheme: textTheme,
      dividerColor: AppColors.borderGlass,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        foregroundColor: AppColors.textPrimary,
        titleTextStyle: AppText.display(20),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.amber,
          foregroundColor: const Color(0xFF2B1600),
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          textStyle: AppText.display(16, color: const Color(0xFF2B1600)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.amber,
          foregroundColor: const Color(0xFF2B1600),
          elevation: 0,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          textStyle: AppText.display(16, color: const Color(0xFF2B1600)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          side: const BorderSide(color: AppColors.borderGlass, width: 1.5),
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          textStyle: AppText.display(16, color: AppColors.textPrimary),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.amber,
          textStyle: AppText.display(15, color: AppColors.amber),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      iconTheme: const IconThemeData(color: AppColors.textPrimary),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceHigh,
        contentTextStyle: AppText.body(14, color: AppColors.textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        titleTextStyle: AppText.display(22),
        contentTextStyle: AppText.body(15),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.amber),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? const Color(0xFF2B1600) : AppColors.textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? AppColors.amber : AppColors.surfaceHigh,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.surfaceHigh,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: AppText.body(12, color: AppColors.textPrimary),
      ),
    );
  }
}
