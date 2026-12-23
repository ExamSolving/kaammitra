import 'package:flutter/services.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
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
    this.autofillHints,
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
  final Iterable<String>? autofillHints;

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
          Text(label, style: text.labelLarge?.copyWith(color: AppColors.ink)),
          const SizedBox(height: AppSpacing.xs),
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
            style: text.bodyLarge,
            decoration: InputDecoration(
              prefixText: prefixText,
              prefixStyle: text.bodyLarge,
              hintText: hint,
              hintStyle: text.bodyLarge?.copyWith(color: AppColors.inkMuted),
              helperText: helper,
              helperMaxLines: 3,
              errorText: error,
              errorMaxLines: 3,
              suffixIcon: error == null
                  ? null
                  : Icon(Icons.error_outline, color: colors.error),
              filled: true,
              fillColor: isEnabled ? AppColors.surface : AppColors.canvas,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
                vertical: AppSpacing.md,
              ),
              enabledBorder: border(AppColors.borderStrong),
              disabledBorder: border(AppColors.border),
              focusedBorder: border(colors.primary, width: 2),
              errorBorder: border(colors.error),
              focusedErrorBorder: border(colors.error, width: 2),
            ),
          ),
        ],
      ),
    );
  }
}
