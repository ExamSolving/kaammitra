import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:material_ui/material_ui.dart';

/// A large single choice. The tick shows selection as well as the colour.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    required this.title,
    required this.isSelected,
    required this.onTap,
    this.body,
    this.icon,
    this.accent,
    this.accentSoft,
    super.key,
  });

  final String title;
  final String? body;
  final IconData? icon;

  /// Colours of the choice, for example orange for the worker side.
  final Color? accent;
  final Color? accentSoft;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final Color accent = this.accent ?? colors.primary;
    final Color accentSoft = this.accentSoft ?? colors.primaryContainer;

    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? accentSoft : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          side: BorderSide(
            color: isSelected ? accent : context.palette.border,
            width: isSelected ? 1.8 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
                vertical: AppSpacing.md,
              ),
              child: Row(
                children: <Widget>[
                  if (icon != null) ...<Widget>[
                    IconBadge(
                      icon: icon!,
                      size: 46,
                      color: accent,
                      background: isSelected ? colors.surface : accentSoft,
                    ),
                    const SizedBox(width: AppSpacing.md),
                  ],
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          style: text.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (body != null)
                          Text(
                            body!,
                            style: text.bodyMedium?.copyWith(
                              color: context.palette.inkMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Icon(
                    isSelected ? Icons.check_circle : Icons.circle_outlined,
                    color: isSelected ? accent : context.palette.inputBorder,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
