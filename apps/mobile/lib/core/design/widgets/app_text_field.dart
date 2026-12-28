import 'package:flutter/services.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:material_ui/material_ui.dart';

/// Text input with its label always visible above the box.
class AppTextField extends StatelessWidget {
  const AppTextField({
    required this.label,
    this.controller,
    this.hint,
    this.helper,
    this.error,
    this.keyboardType,
    this.inputFormatters,
    this.textInputAction,
    this.maxLength,
    this.maxLines = 1,
    this.isEnabled = true,
    this.onChanged,
    this.prefixText,
    this.prefixIcon,
    this.autofillHints,
    this.isCode = false,
    super.key,
  });

  final String label;
  final TextEditingController? controller;

  /// An example. It disappears while typing, so it never replaces the label.
  final String? hint;
  final String? helper;
  final String? error;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction? textInputAction;
  final int? maxLength;
  final int maxLines;
  final bool isEnabled;
  final ValueChanged<String>? onChanged;

  /// Fixed text inside the box, for example +91.
  final String? prefixText;
  final IconData? prefixIcon;
  final Iterable<String>? autofillHints;

  /// Large, wide digits in the middle, for the code from an SMS.
  final bool isCode;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;

    OutlineInputBorder border(Color color, {double width = 1}) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: text.labelLarge?.copyWith(color: context.palette.ink),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            enabled: isEnabled,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            textInputAction: textInputAction,
            maxLength: maxLength,
            maxLines: maxLines,
            onChanged: onChanged,
            autofillHints: autofillHints,
            textAlign: isCode ? TextAlign.center : TextAlign.start,
            style: isCode
                ? text.headlineMedium?.copyWith(letterSpacing: 10)
                : text.bodyLarge,
            decoration: InputDecoration(
              prefixIcon: _prefix(context, text),
              prefixIconConstraints: const BoxConstraints(minHeight: 54),
              hintText: hint,
              hintStyle: text.bodyLarge?.copyWith(
                color: context.palette.borderStrong,
              ),
              helperStyle: text.bodyMedium?.copyWith(
                color: context.palette.inkMuted,
              ),
              errorStyle: text.bodyMedium?.copyWith(color: colors.error),
              counterStyle: text.labelMedium?.copyWith(
                color: context.palette.inkMuted,
              ),
              helperText: helper,
              helperMaxLines: 3,
              errorText: error,
              errorMaxLines: 3,
              suffixIcon: error == null
                  ? null
                  : Icon(Icons.error_outline, color: colors.error),
              filled: true,
              fillColor: isEnabled
                  ? context.palette.surface
                  : context.palette.canvas,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
                vertical: 14,
              ),
              enabledBorder: border(context.palette.inputBorder),
              disabledBorder: border(context.palette.border),
              focusedBorder: border(colors.primary, width: 1.8),
              errorBorder: border(colors.error),
              focusedErrorBorder: border(colors.error, width: 1.8),
            ),
          ),
        ],
      ),
    );
  }

  /// Visible before typing too, unlike the usual prefix text.
  Widget? _prefix(BuildContext context, TextTheme text) {
    final IconData? icon = prefixIcon;
    final String? fixed = prefixText;
    if (icon == null && fixed == null) {
      return null;
    }
    return Padding(
      padding: const EdgeInsets.only(left: 14, right: AppSpacing.sm),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null)
            Icon(icon, size: 22, color: context.palette.inkMuted),
          if (fixed != null) ...<Widget>[
            Text(
              fixed.trim(),
              style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            Container(
              width: 1,
              height: 22,
              margin: const EdgeInsets.only(left: 10, right: AppSpacing.xs),
              color: context.palette.border,
            ),
          ],
        ],
      ),
    );
  }
}
