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

    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.canvas,
      fontFamily: _body,
      fontFamilyFallback: _bodyFallback,
      textTheme: _textTheme,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(AppSizes.button),
          textStyle: _textTheme.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: accentSoft,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith(
          (Set<WidgetState> states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? accent
                : AppColors.inkMuted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (Set<WidgetState> states) => _textTheme.labelMedium?.copyWith(
            color: states.contains(WidgetState.selected)
                ? accent
                : AppColors.inkMuted,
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
      color: AppColors.ink,
    ),
    titleLarge: TextStyle(
      fontFamily: 'Anek',
      fontFamilyFallback: <String>['AnekDevanagari'],
      fontSize: 22,
      height: 30 / 22,
      fontWeight: FontWeight.w700,
      color: AppColors.ink,
    ),
    titleMedium: TextStyle(
      fontFamily: 'Anek',
      fontFamilyFallback: <String>['AnekDevanagari'],
      fontSize: 18,
      height: 26 / 18,
      fontWeight: FontWeight.w600,
      color: AppColors.ink,
    ),
    bodyLarge: TextStyle(
      fontFamily: _body,
      fontFamilyFallback: _bodyFallback,
      fontSize: 16,
      height: 26 / 16,
      fontWeight: FontWeight.w400,
      color: AppColors.ink,
    ),
    bodyMedium: TextStyle(
      fontFamily: _body,
      fontFamilyFallback: _bodyFallback,
      fontSize: 14,
      height: 22 / 14,
      fontWeight: FontWeight.w400,
      color: AppColors.ink,
    ),
    labelLarge: TextStyle(
      fontFamily: _body,
      fontFamilyFallback: _bodyFallback,
      fontSize: 14,
      height: 20 / 14,
      fontWeight: FontWeight.w600,
    ),
    labelMedium: TextStyle(
      fontFamily: _body,
      fontFamilyFallback: _bodyFallback,
      fontSize: 12,
      height: 18 / 12,
      fontWeight: FontWeight.w600,
    ),
  );
}
