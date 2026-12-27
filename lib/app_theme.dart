import 'package:flutter/material.dart';

enum AppPalette { light, dark, highContrast, deuteranopia, tritanopia, protanopia }

class AppColors {
  static final ValueNotifier<AppPalette> selectedPalette =
      ValueNotifier(AppPalette.light);

  static Color get anaRenk => switch (selectedPalette.value) {
    AppPalette.light => const Color(0xFF33428F),
    AppPalette.dark => const Color(0xFF1E3A8A),
    AppPalette.highContrast => Colors.black,
    AppPalette.deuteranopia || AppPalette.protanopia =>
      const Color(0xFF0072B2),
    AppPalette.tritanopia => const Color(0xFF008080),
  };

  static Color get arkaPlan => switch (selectedPalette.value) {
    AppPalette.light => const Color(0xFFF2F5FA),
    AppPalette.dark => const Color(0xFF121212),
    AppPalette.highContrast => Colors.black,
    AppPalette.deuteranopia ||
    AppPalette.tritanopia ||
    AppPalette.protanopia => const Color(0xFFF8FAFC),
  };

  static Color get kartYuzey => switch (selectedPalette.value) {
    AppPalette.light => Colors.white,
    AppPalette.dark => const Color(0xFF1E293B),
    AppPalette.highContrast => Colors.white,
    AppPalette.deuteranopia ||
    AppPalette.tritanopia ||
    AppPalette.protanopia => Colors.white,
  };

  static Color get yaziAna => switch (selectedPalette.value) {
    AppPalette.light => const Color(0xFF171D2F),
    AppPalette.dark => const Color(0xFFF8FAFC),
    AppPalette.highContrast => Colors.black,
    AppPalette.deuteranopia ||
    AppPalette.tritanopia ||
    AppPalette.protanopia => const Color(0xFF0F172A),
  };

  static Color get yaziIkincil => switch (selectedPalette.value) {
    AppPalette.light => const Color(0xFF71809A),
    AppPalette.dark => const Color(0xFF94A3B8),
    AppPalette.highContrast => const Color(0xFF475569),
    AppPalette.deuteranopia ||
    AppPalette.tritanopia ||
    AppPalette.protanopia => const Color(0xFF475569),
  };

  static Color get yaziPasif => switch (selectedPalette.value) {
    AppPalette.light => const Color(0xFFD5DEEA),
    AppPalette.dark => const Color(0xFFCBD5E1),
    AppPalette.highContrast => const Color(0xFF64748B),
    AppPalette.deuteranopia ||
    AppPalette.tritanopia ||
    AppPalette.protanopia => const Color(0xFF64748B),
  };

  static Color get hataAna => switch (selectedPalette.value) {
    AppPalette.light => const Color(0xFFC83D32),
    AppPalette.dark => const Color(0xFFF87171),
    AppPalette.highContrast => const Color(0xFFB91C1C),
    AppPalette.deuteranopia => const Color(0xFFD55E00),
    AppPalette.tritanopia => const Color(0xFFE11D48),
    AppPalette.protanopia => const Color(0xFFD97706),
  };

  static Color get hataKoyu => switch (selectedPalette.value) {
    AppPalette.light => const Color(0xFF921E24),
    AppPalette.dark => const Color(0xFFEF4444),
    AppPalette.highContrast => const Color(0xFF7F1D1D),
    AppPalette.deuteranopia => const Color(0xFF9A3412),
    AppPalette.tritanopia => const Color(0xFF9F1239),
    AppPalette.protanopia => const Color(0xFFB45309),
  };

  static Color get hataArkaPlan => switch (selectedPalette.value) {
    AppPalette.light => const Color(0xFFFFF2F2),
    AppPalette.dark => const Color(0xFF450A0A),
    AppPalette.highContrast => Colors.white,
    AppPalette.deuteranopia => const Color(0xFFFFF7ED),
    AppPalette.tritanopia => const Color(0xFFFFF1F2),
    AppPalette.protanopia => const Color(0xFFFFFBEB),
  };

  static Color get hataKenarlik => switch (selectedPalette.value) {
    AppPalette.light => const Color(0xFFF1C5C8),
    AppPalette.dark => const Color(0xFF991B1B),
    AppPalette.highContrast => Colors.black,
    AppPalette.deuteranopia => const Color(0xFFFDBA74),
    AppPalette.tritanopia => const Color(0xFFFDA4AF),
    AppPalette.protanopia => const Color(0xFFFCD34D),
  };
}

class AppTheme {
  static ThemeData themeFor(AppPalette palette) => _createTheme(
    brightness: palette == AppPalette.dark
        ? Brightness.dark
        : Brightness.light,
  );

  static ThemeData get darkTheme => _createTheme(brightness: Brightness.dark);

  static ThemeData _createTheme({required Brightness brightness}) {
    final isDark = brightness == Brightness.dark;
    final colors = isDark
        ? ColorScheme.dark(
            primary: AppColors.anaRenk,
            surface: AppColors.kartYuzey,
            error: AppColors.hataAna,
            onPrimary: Colors.white,
            onSurface: AppColors.yaziAna,
            onError: Colors.white,
          )
        : ColorScheme.light(
            primary: AppColors.anaRenk,
            surface: AppColors.kartYuzey,
            error: AppColors.hataAna,
            onPrimary: Colors.white,
            onSurface: AppColors.yaziAna,
            onError: Colors.white,
          );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: AppColors.arkaPlan,
      colorScheme: colors,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.arkaPlan,
        foregroundColor: AppColors.yaziAna,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.kartYuzey,
        indicatorColor: isDark
            ? const Color(0xFF334155)
            : const Color(0xFFE4EAFE),
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 10,
            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            color: selected ? AppColors.anaRenk : AppColors.yaziIkincil,
          );
        }),
      ),
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: AppColors.yaziAna),
        bodyMedium: TextStyle(color: AppColors.yaziIkincil),
      ),
    );
  }
}
