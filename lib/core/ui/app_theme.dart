import 'package:material_ui/material_ui.dart';

abstract final class NutriColors {
  static const background = Color(0xFF18191B);
  static const surface = Color(0xFF252629);
  static const raised = Color(0xFF303033);
  static const primary = Color(0xFFF49A51);
  static const secondary = Color(0xFFE6BE91);
  static const water = Color(0xFFC6B9A6);
  static const accent = Color(0xFFDB9275);
  static const muted = Color(0xFFB0ACA6);
  static const foreground = Color(0xFFF5F1EB);
}

abstract final class NutriTheme {
  static ThemeData get dark {
    final scheme =
    ColorScheme.fromSeed(
      seedColor: NutriColors.primary,
      brightness: Brightness.dark,
    ).copyWith(
      primary: NutriColors.primary,
      secondary: NutriColors.secondary,
      surface: NutriColors.surface,
      onPrimary: const Color(0xFF28190D),
      onSecondary: const Color(0xFF281E15),
      onSurface: NutriColors.foreground,
      onSurfaceVariant: NutriColors.muted,
      outline: const Color(0xFF827A72),
      outlineVariant: const Color(0xFF494644),
    );
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: NutriColors.background,
      canvasColor: NutriColors.background,
      appBarTheme: AppBarTheme(
        backgroundColor: NutriColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: NutriColors.foreground,
          letterSpacing: -.6,
        ),
      ),
      cardTheme: CardThemeData(
        color: NutriColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        floatingLabelBehavior: FloatingLabelBehavior.always,
        alignLabelWithHint: true,
        filled: true,
        fillColor: NutriColors.raised,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFF494644)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFF494644)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: NutriColors.primary),
        ),
        errorMaxLines: 5,
        helperMaxLines: 5,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(44, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
          ),
          textStyle: base.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(44, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: NutriColors.primary,
        foregroundColor: Color(0xFF28190D),
        elevation: 2,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: NutriColors.background,
        showDragHandle: true,
        modalBarrierColor: Color(0xB3000000),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: NutriColors.surface,
        indicatorColor: NutriColors.primary.withValues(alpha: .16),
        height: 76,
        labelTextStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        materialTapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        side: const BorderSide(color: NutriColors.muted, width: 1.5),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        minVerticalPadding: 12,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: NutriColors.raised,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      chipTheme: base.chipTheme.copyWith(
        selectedColor: NutriColors.primary.withValues(alpha: .18),
        checkmarkColor: NutriColors.primary,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        side: const BorderSide(color: Color(0xFF59524C)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(
        color: Colors.white.withValues(alpha: .07),
      ),
    );
  }
}
