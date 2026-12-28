import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:material_ui/material_ui.dart';

/// Rows that belong together, with thin lines between them.
class RowGroup extends StatelessWidget {
  const RowGroup({required this.children, this.title, super.key});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final String? title = this.title;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.xs,
              bottom: AppSpacing.sm,
            ),
            child: Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: context.palette.inkMuted),
            ),
          ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: <Widget>[
              for (final (int index, Widget child)
                  in children.indexed) ...<Widget>[
                if (index > 0)
                  const Divider(indent: 68, endIndent: AppSpacing.screen),
                child,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// One line that opens something or shows a value.
class AppRow extends StatelessWidget {
  const AppRow({
    required this.icon,
    required this.label,
    this.body,
    this.onTap,
    this.trailing,
    this.color,
    this.background,
    super.key,
  });

  final IconData icon;
  final String label;
  final String? body;
  final VoidCallback? onTap;

  /// An arrow when nothing else is given and the row can be tapped.
  final Widget? trailing;

  /// For rows with their own meaning, such as deleting.
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final String? body = this.body;
    return ListTile(
      minTileHeight: 60,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
      horizontalTitleGap: AppSpacing.md,
      leading: IconBadge(
        icon: icon,
        size: 40,
        color: color,
        background: background,
      ),
      title: Text(
        label,
        style: text.bodyLarge?.copyWith(
          fontWeight: FontWeight.w500,
          color: color ?? context.palette.ink,
        ),
      ),
      subtitle: body == null
          ? null
          : Text(
              body,
              style: text.bodyMedium?.copyWith(color: context.palette.inkMuted),
            ),
      trailing:
          trailing ??
          (onTap == null
              ? null
              : Icon(
                  Icons.chevron_right,
                  size: 22,
                  color: context.palette.borderStrong,
                )),
      onTap: onTap,
    );
  }
}

/// A fact with its label, for example a price or an address.
class InfoRow extends StatelessWidget {
  const InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    super.key,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 20, color: context.palette.borderStrong),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: text.bodyMedium?.copyWith(
                    color: context.palette.inkMuted,
                  ),
                ),
                Text(
                  value,
                  style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
