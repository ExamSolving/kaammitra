import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

enum AppButtonKind { primary, secondary, text, destructive }

/// Every button in the app. Use one primary button per screen, and name the
/// action: "Send enquiry", not "Submit".
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.kind = AppButtonKind.primary,
    this.icon,
    this.isLoading = false,
    this.isExpanded = true,
    super.key,
  });

  final String label;

  /// Null disables the button. Explain the reason near it.
  final VoidCallback? onPressed;
  final AppButtonKind kind;
  final IconData? icon;

  /// Shows progress, keeps the width and ignores more taps.
  final bool isLoading;
  final bool isExpanded;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color accent = Theme.of(context).colorScheme.primary;
    // White words need a deeper colour behind them than coloured words use.
    final Color fill = kind == AppButtonKind.destructive
        ? palette.errorFill
        : accent == palette.orangeDeep
        ? palette.orangeFill
        : palette.primaryFill;
    final bool isFilled =
        kind == AppButtonKind.primary || kind == AppButtonKind.destructive;
    final Color foreground = isFilled ? AppColors.onBrand : accent;

    final ButtonStyle style = FilledButton.styleFrom(
      textStyle: Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(fontSize: 16, height: 24 / 16),
      backgroundColor: isFilled
          ? fill
          : kind == AppButtonKind.secondary
          ? context.palette.surface
          : Colors.transparent,
      foregroundColor: foreground,
      // While loading the button keeps its normal colours.
      disabledBackgroundColor: isFilled
          ? (isLoading ? fill : context.palette.border)
          : Colors.transparent,
      disabledForegroundColor: isLoading
          ? foreground
          : context.palette.inkMuted,
      minimumSize: Size(
        isExpanded ? double.infinity : 48,
        kind == AppButtonKind.text ? AppSizes.minTouch : AppSizes.button,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: kind == AppButtonKind.text ? AppSpacing.md : AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.button),
        side: kind == AppButtonKind.secondary
            ? BorderSide(
                color: onPressed == null && !isLoading
                    ? context.palette.border
                    : accent.withValues(alpha: 0.45),
                width: 1.2,
              )
            : BorderSide.none,
      ),
    );

    return FilledButton(
      style: style,
      onPressed: isLoading ? null : onPressed,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Opacity(
            opacity: isLoading ? 0 : 1,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 20),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Flexible(child: Text(label, textAlign: TextAlign.center)),
              ],
            ),
          ),
          if (isLoading)
            SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: foreground,
                semanticsLabel: AppLocalizations.of(context).loadingLabel,
              ),
            ),
        ],
      ),
    );
  }
}
