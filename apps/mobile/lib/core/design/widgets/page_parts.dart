import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:material_ui/material_ui.dart';

/// A page with its main action always in reach: the content scrolls, and
/// [bottom] stays above the lower edge and above the keyboard.
class PageBody extends StatelessWidget {
  const PageBody({required this.child, this.bottom, super.key});

  /// Scrolls by itself.
  final Widget child;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final Widget? bottom = this.bottom;
    return Column(
      children: <Widget>[
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: bottom != null,
            child: child,
          ),
        ),
        if (bottom != null) BottomBar(child: bottom),
      ],
    );
  }
}

/// The scrolling content of a page with a known, short set of parts. All parts
/// stay alive while scrolling, so a form keeps and checks every field. Long
/// lists of results use a `ListView` instead.
class PageScroll extends StatelessWidget {
  const PageScroll({
    required this.children,
    this.padding = const EdgeInsets.all(AppSpacing.screen),
    this.physics,
    super.key,
  });

  final List<Widget> children;
  final EdgeInsets padding;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    physics: physics,
    // Keeps the last part above the system's navigation bar.
    padding: padding.copyWith(
      bottom: padding.bottom + MediaQuery.paddingOf(context).bottom,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

/// White bar at the lower edge for the main action of a page.
class BottomBar extends StatelessWidget {
  const BottomBar({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.palette.surface,
      boxShadow: context.palette.barShadow,
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.md,
          AppSpacing.screen,
          AppSpacing.md,
        ),
        child: child,
      ),
    ),
  );
}

/// The title of a part of a page, with a short way to more of it.
class SectionHeader extends StatelessWidget {
  const SectionHeader(
    this.title, {
    this.note,
    this.count,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String? note;

  /// How many things follow. Shown as a small number beside the title.
  final int? count;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String? note = this.note;
    final int? count = this.count;
    final String? actionLabel = this.actionLabel;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(child: Text(title, style: text.titleLarge)),
                    if (count != null)
                      Container(
                        margin: const EdgeInsets.only(left: AppSpacing.sm),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                        ),
                        decoration: ShapeDecoration(
                          color: colors.primaryContainer,
                          shape: const StadiumBorder(),
                        ),
                        child: ExcludeSemantics(
                          child: Text(
                            '$count',
                            style: text.labelLarge?.copyWith(
                              color: colors.primary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (note != null)
                  Text(
                    note,
                    style: text.bodyMedium?.copyWith(
                      color: context.palette.inkMuted,
                    ),
                  ),
              ],
            ),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: colors.primary,
                textStyle: text.labelLarge,
              ),
              child: Text(actionLabel),
            ),
        ],
      ),
    );
  }
}

/// Fields that belong together, on one white sheet with a title.
class FormSection extends StatelessWidget {
  const FormSection({
    required this.children,
    this.title,
    this.note,
    this.icon,
    super.key,
  });

  final String? title;
  final String? note;
  final IconData? icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String? title = this.title;
    final String? note = this.note;
    final IconData? icon = this.icon;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.screen),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: context.palette.border),
        boxShadow: context.palette.cardShadow,
      ),
      // Rows and switches inside need something to paint their ripples on.
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (title != null) ...<Widget>[
              Row(
                children: <Widget>[
                  if (icon != null) ...<Widget>[
                    Icon(icon, size: 20, color: colors.primary),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Expanded(child: Text(title, style: text.titleMedium)),
                ],
              ),
              if (note != null)
                Text(
                  note,
                  style: text.bodyMedium?.copyWith(
                    color: context.palette.inkMuted,
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
            ],
            ...children,
          ],
        ),
      ),
    );
  }
}
