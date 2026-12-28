import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Finds something in the list below while typing.
class SearchField extends StatefulWidget {
  const SearchField({
    required this.label,
    required this.onChanged,
    this.hint,
    super.key,
  });

  /// Read aloud, and shown when there is no [hint].
  final String label;
  final String? hint;
  final ValueChanged<String> onChanged;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _clear() {
    _text.clear();
    widget.onChanged('');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.input),
      borderSide: BorderSide(color: color, width: width),
    );
    return Semantics(
      label: widget.label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.input),
          boxShadow: context.palette.cardShadow,
        ),
        child: TextField(
          controller: _text,
          textInputAction: TextInputAction.search,
          style: text.bodyLarge,
          onChanged: (String value) {
            widget.onChanged(value);
            setState(() {});
          },
          decoration: InputDecoration(
            filled: true,
            fillColor: context.palette.surface,
            hintText: widget.hint ?? widget.label,
            hintStyle: text.bodyLarge?.copyWith(
              color: context.palette.inkMuted,
            ),
            prefixIcon: Icon(Icons.search, color: colors.primary),
            suffixIcon: _text.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    tooltip: AppLocalizations.of(context).actionRemove,
                    onPressed: _clear,
                  ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screen,
              vertical: 14,
            ),
            enabledBorder: border(context.palette.border, 1),
            focusedBorder: border(colors.primary, 1.8),
          ),
        ),
      ),
    );
  }
}
