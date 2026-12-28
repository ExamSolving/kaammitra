import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:material_ui/material_ui.dart';

/// The two logo colours mark the two sides of the app: blue for customers
/// and orange for workers, in the light and in the dark theme.
abstract final class AppTheme {
  static ThemeData light({required bool isWorkerMode}) =>
      _build(AppPalette.light, isWorkerMode: isWorkerMode);

  static ThemeData dark({required bool isWorkerMode}) =>
      _build(AppPalette.dark, isWorkerMode: isWorkerMode);

  static ThemeData _build(AppPalette palette, {required bool isWorkerMode}) {
    final Color accent = isWorkerMode ? palette.orangeDeep : palette.primary;
    final Color accentSoft = isWorkerMode
        ? palette.orangeSoft
        : palette.primarySoft;
    final Color fill = isWorkerMode ? palette.orangeFill : palette.primaryFill;
    final TextTheme textTheme = _textTheme(palette.ink);

    final ColorScheme scheme =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: palette.isDark ? Brightness.dark : Brightness.light,
        ).copyWith(
          primary: accent,
          onPrimary: palette.onAccent,
          primaryContainer: accentSoft,
          onPrimaryContainer: accent,
          secondaryContainer: accentSoft,
          onSecondaryContainer: accent,
          surface: palette.surface,
          onSurface: palette.ink,
          surfaceContainerHigh: palette.sheet,
          onSurfaceVariant: palette.inkMuted,
          outline: palette.borderStrong,
          outlineVariant: palette.border,
          error: palette.error,
          onError: palette.onAccent,
        );

    final BorderRadius buttonRadius = BorderRadius.circular(AppRadius.button);
    const BorderRadius sheetRadius = BorderRadius.vertical(
      top: Radius.circular(AppRadius.sheet),
    );
    bool isOn(Set<WidgetState> states) => states.contains(WidgetState.selected);
    bool isOff(Set<WidgetState> states) =>
        states.contains(WidgetState.disabled);

    return ThemeData(
      extensions: <AppPalette>[palette],
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.canvas,
      fontFamily: _body,
      fontFamilyFallback: _bodyFallback,
      textTheme: textTheme,
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        // The bar belongs to the page and lifts off only while scrolling.
        backgroundColor: WidgetStateColor.resolveWith(
          (Set<WidgetState> states) =>
              states.contains(WidgetState.scrolledUnder)
              ? palette.surface
              : palette.canvas,
        ),
        foregroundColor: palette.ink,
        surfaceTintColor: Colors.transparent,
        shadowColor: palette.shadow.withValues(alpha: 0.2),
        elevation: 0,
        scrolledUnderElevation: 3,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(AppSizes.button),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: buttonRadius),
        ),
      ),
      // Every choice in a row looks the same: a pill that fills when chosen.
      chipTheme: ChipThemeData(
        color: WidgetStateProperty.resolveWith(
          (Set<WidgetState> states) => isOff(states)
              ? palette.canvas
              : isOn(states)
              ? accentSoft
              : palette.surface,
        ),
        labelStyle: textTheme.labelLarge?.copyWith(
          color: WidgetStateColor.resolveWith(
            (Set<WidgetState> states) => isOff(states)
                ? palette.borderStrong
                : isOn(states)
                ? accent
                : palette.ink,
          ),
        ),
        side: WidgetStateBorderSide.resolveWith(
          (Set<WidgetState> states) => BorderSide(
            color: isOff(states)
                ? palette.border
                : isOn(states)
                ? accent
                : palette.inputBorder,
            width: isOn(states) ? 1.5 : 1,
          ),
        ),
        shape: const StadiumBorder(),
        showCheckmark: false,
        iconTheme: IconThemeData(size: 18, color: accent),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith(
          (Set<WidgetState> states) =>
              isOn(states) ? fill : palette.inputBorder,
        ),
        thumbColor: const WidgetStatePropertyAll<Color>(AppColors.onBrand),
        trackOutlineColor: const WidgetStatePropertyAll<Color>(
          Colors.transparent,
        ),
        thumbIcon: const WidgetStatePropertyAll<Icon>(
          // Keeps the round part equally large in both positions.
          Icon(Icons.circle, size: 0, color: Colors.transparent),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: BorderSide(color: palette.borderStrong, width: 1.5),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: accent,
        inactiveTrackColor: accentSoft,
        thumbColor: accent,
        trackHeight: 6,
        activeTickMarkColor: Colors.transparent,
        inactiveTickMarkColor: Colors.transparent,
        valueIndicatorColor: palette.notice,
        valueIndicatorTextStyle: textTheme.labelLarge?.copyWith(
          color: AppColors.onBrand,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accent,
        linearTrackColor: accentSoft,
        borderRadius: BorderRadius.circular(AppRadius.small),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.sheet,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sheet),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyLarge?.copyWith(
          color: palette.inkMuted,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.sheet,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: palette.inputBorder,
        dragHandleSize: Size(40, 4),
        shape: RoundedRectangleBorder(borderRadius: sheetRadius),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.notice,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
        ),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: AppColors.onBrand,
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: palette.sheet,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: fill,
        headerForegroundColor: AppColors.onBrand,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sheet),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: palette.sheet,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sheet),
        ),
      ),
      listTileTheme: ListTileThemeData(iconColor: palette.inkMuted),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: palette.surface,
        indicatorColor: accentSoft,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith(
          (Set<WidgetState> states) => IconThemeData(
            size: 24,
            color: isOn(states) ? accent : palette.inkMuted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (Set<WidgetState> states) => textTheme.labelMedium?.copyWith(
            color: isOn(states) ? accent : palette.inkMuted,
          ),
        ),
      ),
    );
  }

  static const String _body = 'Hind';
  static const List<String> _bodyFallback = <String>['HindDevanagari'];

  // Line heights leave room for Devanagari marks. Do not reduce them.
  static TextTheme _textTheme(Color ink) => TextTheme(
    headlineMedium: TextStyle(
      fontFamily: 'Anek',
      fontFamilyFallback: <String>['AnekDevanagari'],
      fontSize: 28,
      height: 36 / 28,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
      color: ink,
    ),
    titleLarge: TextStyle(
      fontFamily: 'Anek',
      fontFamilyFallback: <String>['AnekDevanagari'],
      fontSize: 21,
      height: 30 / 21,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
      color: ink,
    ),
    titleMedium: TextStyle(
      fontFamily: 'Anek',
      fontFamilyFallback: <String>['AnekDevanagari'],
      fontSize: 17,
      height: 25 / 17,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
      color: ink,
    ),
    bodyLarge: TextStyle(
      fontFamily: _body,
      fontFamilyFallback: _bodyFallback,
      fontSize: 16,
      height: 25 / 16,
      fontWeight: FontWeight.w400,
      letterSpacing: 0,
      color: ink,
    ),
    bodyMedium: TextStyle(
      fontFamily: _body,
      fontFamilyFallback: _bodyFallback,
      fontSize: 14,
      height: 22 / 14,
      fontWeight: FontWeight.w400,
      letterSpacing: 0,
      color: ink,
    ),
    labelLarge: TextStyle(
      fontFamily: _body,
      fontFamilyFallback: _bodyFallback,
      fontSize: 14,
      height: 20 / 14,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    ),
    labelMedium: TextStyle(
      fontFamily: _body,
      fontFamilyFallback: _bodyFallback,
      fontSize: 12,
      height: 18 / 12,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    ),
  );
}
