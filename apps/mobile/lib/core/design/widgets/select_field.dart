import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:material_ui/material_ui.dart';

/// The box of every dropdown and of everything else that opens a choice.
class SelectBox extends StatelessWidget {
  const SelectBox({
    required this.onTap,
    this.label,
    this.caption,
    this.value,
    this.hint = '',
    this.icon,
    this.iconColor,
    this.error,
    super.key,
  });

  /// Above the box, as with a text field.
  final String? label;

  /// Small words inside the box, above the value.
  final String? caption;

  /// Null while nothing is chosen; then [hint] is shown.
  final String? value;
  final String hint;
  final IconData? icon;
  final Color? iconColor;
  final String? error;

  /// Null while it cannot be changed.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String? label = this.label;
    final String? caption = this.caption;
    final String? value = this.value;
    final String? error = this.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (label != null) ...<Widget>[
          Text(
            label,
            style: text.labelLarge?.copyWith(color: context.palette.ink),
          ),
          const SizedBox(height: 6),
        ],
        Semantics(
          button: true,
          child: Material(
            color: onTap == null
                ? context.palette.canvas
                : context.palette.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
              side: BorderSide(
                color: error == null
                    ? context.palette.inputBorder
                    : colors.error,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 54),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: AppSpacing.sm,
                  ),
                  child: Row(
                    children: <Widget>[
                      if (icon != null) ...<Widget>[
                        Icon(
                          icon,
                          size: 22,
                          color: iconColor ?? colors.primary,
                        ),
                        const SizedBox(width: AppSpacing.md),
                      ],
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            if (caption != null && value != null)
                              Text(
                                caption,
                                style: text.labelMedium?.copyWith(
                                  color: context.palette.inkMuted,
                                ),
                              ),
                            Text(
                              value ?? hint,
                              style: text.bodyLarge?.copyWith(
                                fontWeight: value == null
                                    ? FontWeight.w400
                                    : FontWeight.w500,
                                color: value == null
                                    ? context.palette.inkMuted
                                    : context.palette.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: context.palette.inkMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              error,
              style: text.bodyMedium?.copyWith(color: context.palette.error),
            ),
          ),
      ],
    );
  }
}

/// A dropdown. The choices open as a sheet with large rows, which is easier
/// to use with a thumb than a small menu.
class AppSelectField<T> extends StatelessWidget {
  const AppSelectField({
    required this.label,
    required this.hint,
    required this.options,
    required this.value,
    required this.onChanged,
    this.icon,
    this.error,
    super.key,
  });

  final String label;
  final String hint;
  final List<SheetOption<T>> options;
  final T? value;

  /// Null while it cannot be changed.
  final ValueChanged<T>? onChanged;
  final IconData? icon;
  final String? error;

  Future<void> _open(BuildContext context) async {
    final T? chosen = await showOptionSheet<T>(
      context,
      title: label,
      selected: value,
      options: options,
    );
    if (chosen != null) {
      onChanged?.call(chosen);
    }
  }

  @override
  Widget build(BuildContext context) => SelectBox(
    label: label,
    hint: hint,
    icon: icon,
    error: error,
    value: options
        .where((SheetOption<T> option) => option.value == value)
        .firstOrNull
        ?.label,
    onTap: onChanged == null ? null : () => _open(context),
  );
}
