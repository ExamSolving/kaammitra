import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:kaammitra_mobile/features/notifications/presentation/widgets/notification_look.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// One message in the list. A swipe to either side deletes it.
class NotificationTile extends StatelessWidget {
  const NotificationTile({
    required this.item,
    required this.now,
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
    required this.onDelete,
    super.key,
  });

  final AppNotification item;
  final DateTime now;

  /// Null while nothing is being selected.
  final bool? isSelected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => Dismissible(
    key: ValueKey<String>('swipe ${item.id}'),
    direction: isSelected == null
        ? DismissDirection.horizontal
        : DismissDirection.none,
    background: const _DeleteBackground(alignment: Alignment.centerLeft),
    secondaryBackground: const _DeleteBackground(
      alignment: Alignment.centerRight,
    ),
    onDismissed: (_) => onDelete(),
    child: Semantics(
      selected: isSelected,
      child: AppCard(
        onTap: onTap,
        onLongPress: onLongPress,
        color: (isSelected ?? false)
            ? Theme.of(context).colorScheme.primaryContainer
            : null,
        borderColor: (isSelected ?? false) || !item.isRead
            ? Theme.of(context).colorScheme.primary.withValues(
                alpha: (isSelected ?? false) ? 1 : 0.35,
              )
            : null,
        padding: const EdgeInsets.all(14),
        child: _content(context),
      ),
    ),
  );

  Widget _content(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = context.palette;
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String language = Localizations.localeOf(context).languageCode;
    final NotificationLook look = NotificationLook.of(item.kind, palette);
    final bool? isSelected = this.isSelected;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (isSelected == null)
          IconBadge(
            icon: look.icon,
            size: 44,
            color: look.color,
            background: look.background,
          )
        else
          SizedBox.square(
            dimension: 44,
            child: Icon(
              isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 26,
              color: isSelected ? colors.primary : palette.borderStrong,
            ),
          ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      item.title.resolve(language),
                      style: text.bodyLarge?.copyWith(
                        fontWeight: item.isRead
                            ? FontWeight.w500
                            : FontWeight.w700,
                      ),
                    ),
                  ),
                  if (!item.isRead)
                    Semantics(
                      label: l10n.notificationsNew,
                      child: Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(
                          left: AppSpacing.sm,
                          top: AppSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.primary,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                item.body.resolve(language),
                style: text.bodyMedium?.copyWith(color: palette.inkMuted),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                _time(context, l10n),
                style: text.labelMedium?.copyWith(color: palette.inkMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// How long ago for today, the time for yesterday, otherwise the day.
  String _time(BuildContext context, AppLocalizations l10n) {
    final MaterialLocalizations format = MaterialLocalizations.of(context);
    final DateTime time = item.createdAt.toLocal();
    final Duration ago = now.difference(time);
    if (DateUtils.isSameDay(time, now)) {
      return ago.inMinutes < 1
          ? l10n.notificationsNow
          : ago.inHours < 1
          ? l10n.notificationsMinutes(ago.inMinutes)
          : l10n.notificationsHours(ago.inHours);
    }
    return DateUtils.isSameDay(time, DateUtils.addDaysToDate(now, -1))
        ? format.formatTimeOfDay(TimeOfDay.fromDateTime(time))
        : format.formatMediumDate(time);
  }
}

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground({required this.alignment});

  final Alignment alignment;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.palette.errorFill,
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
    child: Align(
      alignment: alignment,
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        child: Icon(Icons.delete_outline, color: AppColors.onBrand),
      ),
    ),
  );
}
