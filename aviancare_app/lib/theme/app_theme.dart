import 'package:flutter/material.dart';

class AppColors {
  static const Color primary = Color(0xFF4846BE);
  static const Color primaryDark = Color(0xFF383690);
  static const Color primaryDeep = Color(0xFF212450);
  static const Color primaryLight = Color(0xFFEBEAFF);
  static const Color accent = Color(0xFFFFC459);
  static const Color accentLight = Color(0xFFFFF4D9);
  static const Color accentDark = Color(0xFF89510B);

  static const Color background = Color(0xFFF3F4FC);

  /// Page background when action is needed, and when it is critical.
  static const Color warningPage = Color(0xFFFF9500);
  static const Color criticalPage = Color(0xFFFF3B3B);

  /// Banner on those pages: dark enough to stand out from them.
  static const Color warningBanner = Color(0xFF7A3300);
  static const Color criticalBanner = Color(0xFF8A0F24);
  static const Color surface = Colors.white;
  static const Color surfaceVariant = Color(0xFFF4F5FB);
  static const Color textPrimary = Color(0xFF191E40);
  static const Color textSecondary = Color(0xFF606783);
  static const Color border = Color(0xFFE3E5F1);

  static const Color normal = Color(0xFF08765F);
  static const Color normalBg = Color(0xFFDDF7EF);
  static const Color warning = Color(0xFFA64B0E);
  static const Color warningBg = Color(0xFFFFF0DE);
  static const Color critical = Color(0xFFC23450);
  static const Color criticalBg = Color(0xFFFFE9EF);
  static const Color info = Color(0xFF1766AD);
  static const Color infoBg = Color(0xFFE4F3FF);

  // Gradient pairs
  static const List<Color> heroGradient = [
    Color(0xFF4846BE),
    Color(0xFF252858),
  ];
  static const List<Color> warmGradient = [
    Color(0xFFAC500F),
    Color(0xFF91303D),
  ];
  static const List<Color> coolGradient = [
    Color(0xFF2673BD),
    Color(0xFF3446A6),
  ];
  static const List<Color> dangerGradient = [
    Color(0xFFCC3C54),
    Color(0xFF932054),
  ];
  static const List<Color> nightGradient = [
    Color(0xFF302D78),
    Color(0xFF171A40),
  ];
}

class AppTheme {
  static ThemeData get lightTheme {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        secondary: AppColors.accent,
        surface: AppColors.surface,
        error: AppColors.critical,
      ),
      scaffoldBackgroundColor: AppColors.background,
      textTheme: base.textTheme
          .apply(
            bodyColor: AppColors.textPrimary,
            displayColor: AppColors.textPrimary,
          )
          .copyWith(
            bodyLarge: base.textTheme.bodyLarge!.copyWith(
              fontSize: 15,
              color: AppColors.textPrimary,
            ),
            bodyMedium: base.textTheme.bodyMedium!.copyWith(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        shadowColor: AppColors.border,
        titleTextStyle: base.textTheme.titleLarge!.copyWith(
          color: AppColors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: AppColors.primaryDeep.withValues(alpha: .28),
        elevation: 3,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
        titleTextStyle: base.textTheme.bodyLarge!.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
        subtitleTextStyle: base.textTheme.bodyMedium!.copyWith(
          fontSize: 13,
          color: AppColors.textSecondary,
        ),
        leadingAndTrailingTextStyle: base.textTheme.bodySmall!.copyWith(
          fontSize: 12,
          color: AppColors.textSecondary,
        ),
        iconColor: AppColors.textSecondary,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.border),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        titleTextStyle: base.textTheme.titleLarge!.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: AppColors.textPrimary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceVariant,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 17,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.8),
        ),
        labelStyle: TextStyle(color: AppColors.textSecondary, fontSize: 14),
        hintStyle: TextStyle(color: AppColors.textSecondary, fontSize: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 56),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: base.textTheme.labelLarge!.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primaryLight,
        elevation: 0,
        shadowColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return base.textTheme.labelMedium!.copyWith(
            fontSize: 11.5,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? AppColors.primary
                : AppColors.textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          return IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? AppColors.primary
                : AppColors.textSecondary,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surfaceVariant,
        selectedColor: AppColors.primaryLight,
        shape: const StadiumBorder(),
        labelStyle: base.textTheme.labelLarge!.copyWith(
          fontSize: 13,
          color: AppColors.textPrimary,
        ),
        side: BorderSide.none,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return AppColors.primaryLight;
            }
            return AppColors.surface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return AppColors.primary;
            }
            return AppColors.textSecondary;
          }),
          textStyle: WidgetStatePropertyAll(
            base.textTheme.labelLarge!.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          side: const WidgetStatePropertyAll(
            BorderSide(color: AppColors.border),
          ),
        ),
      ),
    );
  }
}
