import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:material_ui/material_ui.dart';

/// The two logo colours mark the two sides of the app: blue for customers
/// and orange for workers. Dark mode is planned for later and only needs new values.
abstract final class AppTheme {
  static ThemeData light({required bool isWorkerMode}) {
    final Color accent = isWorkerMode
        ? AppColors.orangeDeep
        : AppColors.primary;
    final Color accentSoft = isWorkerMode
        ? AppColors.orangeSoft
        : AppColors.primarySoft;

    final ColorScheme scheme = ColorScheme.fromSeed(seedColor: accent).copyWith(
      primary: accent,
      onPrimary: AppColors.surface,
      primaryContainer: accentSoft,
      onPrimaryContainer: accent,
      secondaryContainer: accentSoft,
      onSecondaryContainer: accent,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.inkMuted,
      outline: AppColors.borderStrong,
      outlineVariant: AppColors.border,
      error: AppColors.error,
      onError: AppColors.surface,
    );

    final BorderRadius buttonRadius = BorderRadius.circular(AppRadius.button);
    const BorderRadius sheetRadius = BorderRadius.vertical(
      top: Radius.circular(AppRadius.sheet),
    );
    bool isOn(Set<WidgetState> states) => states.contains(WidgetState.selected);
    bool isOff(Set<WidgetState> states) =>
        states.contains(WidgetState.disabled);

    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.canvas,
      fontFamily: _body,
      fontFamilyFallback: _bodyFallback,
      textTheme: _textTheme,
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        // The bar belongs to the page and lifts off only while scrolling.
        backgroundColor: WidgetStateColor.resolveWith(
          (Set<WidgetState> states) =>
              states.contains(WidgetState.scrolledUnder)
              ? AppColors.surface
              : AppColors.canvas,
        ),
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        shadowColor: const Color(0x33022366),
        elevation: 0,
        scrolledUnderElevation: 3,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(AppSizes.button),
          textStyle: _textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: buttonRadius),
        ),
      ),
      // Every choice in a row looks the same: a pill that fills when chosen.
      chipTheme: ChipThemeData(
        color: WidgetStateProperty.resolveWith(
          (Set<WidgetState> states) => isOff(states)
              ? AppColors.canvas
              : isOn(states)
              ? accentSoft
              : AppColors.surface,
        ),
        labelStyle: _textTheme.labelLarge?.copyWith(
          color: WidgetStateColor.resolveWith(
            (Set<WidgetState> states) => isOff(states)
                ? AppColors.borderStrong
                : isOn(states)
                ? accent
                : AppColors.ink,
          ),
        ),
        side: WidgetStateBorderSide.resolveWith(
          (Set<WidgetState> states) => BorderSide(
            color: isOff(states)
                ? AppColors.border
                : isOn(states)
                ? accent
                : AppColors.inputBorder,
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
              isOn(states) ? accent : AppColors.inputBorder,
        ),
        thumbColor: const WidgetStatePropertyAll<Color>(AppColors.surface),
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
        side: const BorderSide(color: AppColors.borderStrong, width: 1.5),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: accent,
        inactiveTrackColor: accentSoft,
        thumbColor: accent,
        trackHeight: 6,
        activeTickMarkColor: Colors.transparent,
        inactiveTickMarkColor: Colors.transparent,
        valueIndicatorColor: AppColors.ink,
        valueIndicatorTextStyle: _textTheme.labelLarge?.copyWith(
          color: AppColors.surface,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accent,
        linearTrackColor: accentSoft,
        borderRadius: BorderRadius.circular(AppRadius.small),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sheet),
        ),
        titleTextStyle: _textTheme.titleLarge,
        contentTextStyle: _textTheme.bodyLarge?.copyWith(
          color: AppColors.inkMuted,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: AppColors.inputBorder,
        dragHandleSize: Size(40, 4),
        shape: RoundedRectangleBorder(borderRadius: sheetRadius),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
        ),
        contentTextStyle: _textTheme.bodyMedium?.copyWith(
          color: AppColors.surface,
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: accent,
        headerForegroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sheet),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sheet),
        ),
      ),
      listTileTheme: const ListTileThemeData(iconColor: AppColors.inkMuted),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: AppColors.surface,
        indicatorColor: accentSoft,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith(
          (Set<WidgetState> states) => IconThemeData(
            size: 24,
            color: isOn(states) ? accent : AppColors.inkMuted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (Set<WidgetState> states) => _textTheme.labelMedium?.copyWith(
            color: isOn(states) ? accent : AppColors.inkMuted,
          ),
        ),
      ),
    );
  }

  static const String _body = 'Hind';
  static const List<String> _bodyFallback = <String>['HindDevanagari'];

  // Line heights leave room for Devanagari marks. Do not reduce them.
  static const TextTheme _textTheme = TextTheme(
    headlineMedium: TextStyle(
      fontFamily: 'Anek',
      fontFamilyFallback: <String>['AnekDevanagari'],
      fontSize: 28,
      height: 36 / 28,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
      color: AppColors.ink,
    ),
    titleLarge: TextStyle(
      fontFamily: 'Anek',
      fontFamilyFallback: <String>['AnekDevanagari'],
      fontSize: 21,
      height: 30 / 21,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
      color: AppColors.ink,
    ),
    titleMedium: TextStyle(
      fontFamily: 'Anek',
      fontFamilyFallback: <String>['AnekDevanagari'],
      fontSize: 17,
      height: 25 / 17,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
      color: AppColors.ink,
    ),
    bodyLarge: TextStyle(
      fontFamily: _body,
      fontFamilyFallback: _bodyFallback,
      fontSize: 16,
      height: 25 / 16,
      fontWeight: FontWeight.w400,
      letterSpacing: 0,
      color: AppColors.ink,
    ),
    bodyMedium: TextStyle(
      fontFamily: _body,
      fontFamilyFallback: _bodyFallback,
      fontSize: 14,
      height: 22 / 14,
      fontWeight: FontWeight.w400,
      letterSpacing: 0,
      color: AppColors.ink,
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
