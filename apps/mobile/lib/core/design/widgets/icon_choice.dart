import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:material_ui/material_ui.dart';

/// Two or three short choices side by side, each with a symbol. The chosen one
/// has a tick, so colour is not alone.
class IconChoice<T> extends StatelessWidget {
  const IconChoice({
    required this.options,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final List<(T value, IconData icon, String label)> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: <Widget>[
        for (final (T value, IconData icon, String label) in options)
          Expanded(
            child: _Cell(
              icon: icon,
              label: label,
              isSelected: value == selected,
              onTap: () => onChanged(value),
            ),
          ),
      ],
    ),
  );
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final AppPalette palette = context.palette;
    final Color color = isSelected ? colors.primary : palette.inkMuted;
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? colors.primaryContainer : palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          side: BorderSide(
            color: isSelected ? colors.primary : palette.border,
            width: isSelected ? 1.8 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xs,
              vertical: AppSpacing.md,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(isSelected ? Icons.check_circle : icon, color: color),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: isSelected ? color : palette.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
