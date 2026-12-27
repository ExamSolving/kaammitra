import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:material_ui/material_ui.dart';

enum NoticeTone {
  info(AppColors.primary, AppColors.primarySoft),
  success(AppColors.success, AppColors.successSoft),
  warning(AppColors.warningText, AppColors.warningSoft),
  error(AppColors.error, AppColors.errorSoft),
  neutral(AppColors.inkMuted, AppColors.canvas);

  const NoticeTone(this.color, this.background);

  final Color color;
  final Color background;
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
        color: tone.background,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: tone == NoticeTone.neutral
            ? Border.all(color: AppColors.border)
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 22, color: tone.color),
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
                      color: tone.color,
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
                            : AppColors.border,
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
