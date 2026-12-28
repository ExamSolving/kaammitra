import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:material_ui/material_ui.dart';

enum NoticeTone {
  info,
  success,
  warning,
  error,
  neutral;

  Color color(AppPalette palette) => switch (this) {
    info => palette.primary,
    success => palette.success,
    warning => palette.warningText,
    error => palette.error,
    neutral => palette.inkMuted,
  };

  Color background(AppPalette palette) => switch (this) {
    info => palette.primarySoft,
    success => palette.successSoft,
    warning => palette.warningSoft,
    error => palette.errorSoft,
    neutral => palette.canvas,
  };
}

/// What is going on, or what to know, in a quiet coloured box.
class NoticeBox extends StatelessWidget {
  const NoticeBox({
    required this.icon,
    required this.message,
    this.title,
    this.tone = NoticeTone.info,
    super.key,
  });

  final IconData icon;
  final String? title;
  final String message;
  final NoticeTone tone;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final String? title = this.title;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: tone.background(context.palette),
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: tone == NoticeTone.neutral
            ? Border.all(color: context.palette.border)
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 22, color: tone.color(context.palette)),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (title != null)
                  Text(
                    title,
                    style: text.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: tone.color(context.palette),
                    ),
                  ),
                Text(message, style: text.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A state in one or two words, with a symbol so colour is not alone.
class StatusPill extends StatelessWidget {
  const StatusPill({
    required this.label,
    required this.color,
    required this.background,
    this.icon,
    super.key,
  });

  final String label;
  final IconData? icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: ShapeDecoration(
      color: background,
      shape: const StadiumBorder(),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (icon != null) ...<Widget>[
          Icon(icon, size: 15, color: color),
          const SizedBox(width: AppSpacing.xs),
        ],
        Flexible(
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: color),
          ),
        ),
      ],
    ),
  );
}

/// Where somebody is in a number of steps: a bar with one part for each.
class StepBar extends StatelessWidget {
  const StepBar({
    required this.step,
    required this.steps,
    required this.label,
    this.title,
    super.key,
  });

  /// Counted from 1.
  final int step;
  final int steps;

  /// For example "Step 2 of 6".
  final String label;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String? title = this.title;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xs,
        AppSpacing.screen,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ExcludeSemantics(
            child: Row(
              children: <Widget>[
                for (int index = 1; index <= steps; index++)
                  Expanded(
                    child: AnimatedContainer(
                      duration: AppDurations.state,
                      height: 5,
                      margin: EdgeInsets.only(
                        right: index == steps ? 0 : AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: index <= step
                            ? colors.primary
                            : context.palette.border,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(label, style: text.labelMedium?.copyWith(color: colors.primary)),
          if (title != null) Text(title, style: text.titleLarge),
        ],
      ),
    );
  }
}
