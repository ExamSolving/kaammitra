import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/session.dart';
import 'package:kaammitra_mobile/features/notifications/application/notification_providers.dart';
import 'package:kaammitra_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:kaammitra_mobile/features/notifications/presentation/widgets/push_permission_card.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({
    required this.onOpen,
    required this.onSignIn,
    required this.onBack,
    super.key,
  });

  /// Opens the page that a message is about.
  final ValueChanged<AppNotification> onOpen;
  final VoidCallback onSignIn;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<AppNotification>> state = ref.watch(
      notificationsProvider,
    );
    final List<String> unread = <String>[
      for (final AppNotification item
          in state.value ?? const <AppNotification>[])
        if (!item.isRead) item.id,
    ];

    return Scaffold(
      appBar: BrandAppBar(
        title: l10n.notificationsTitle,
        onBack: onBack,
        actions: <Widget>[
          if (unread.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.done_all),
              tooltip: l10n.notificationsMarkAll,
              onPressed: () => unawaited(ref.read(markReadProvider)(unread)),
            ),
        ],
      ),
      body: ref.watch(sessionProvider) is GuestSession
          ? MessageView(
              icon: Icons.notifications_outlined,
              message: l10n.notificationsGuest,
              actionLabel: l10n.accountSignIn,
              onAction: onSignIn,
            )
          : ref.watch(currentProfileProvider) == null
          ? const _Loading()
          : state.when(
              skipLoadingOnReload: true,
              loading: () => const _Loading(),
              error: (Object error, StackTrace stack) => LoadErrorView(
                message: failureMessage(l10n, error),
                actionLabel: l10n.actionRetry,
                onAction: () => ref.invalidate(notificationsProvider),
              ),
              data: (List<AppNotification> items) => ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.xs,
                  AppSpacing.screen,
                  AppSpacing.xl,
                ),
                children: <Widget>[
                  const PushPermissionCard(),
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xl),
                      child: MessageView(
                        icon: Icons.notifications_outlined,
                        message: l10n.notificationsEmpty,
                      ),
                    ),
                  for (final AppNotification item in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _NotificationCard(
                        item: item,
                        onTap: () {
                          if (!item.isRead) {
                            unawaited(
                              ref.read(markReadProvider)(<String>[item.id]),
                            );
                          }
                          onOpen(item);
                        },
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(AppSpacing.screen),
    child: SkeletonGroup(child: Skeleton(height: 96)),
  );
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.item, required this.onTap});

  final AppNotification item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String language = Localizations.localeOf(context).languageCode;
    return AppCard(
      onTap: onTap,
      borderColor: item.isRead
          ? context.palette.border
          : colors.primary.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          IconBadge(
            icon: switch (item.kind) {
              'worker' => Icons.badge_outlined,
              'own_reviews' => Icons.star_outline,
              'support' || 'support_ticket' => Icons.support_agent,
              'account_deletion' => Icons.delete_outline,
              'news' => Icons.campaign_outlined,
              'sent_enquiry' ||
              'received_enquiry' => Icons.receipt_long_outlined,
              _ => Icons.notifications_outlined,
            },
            size: 44,
            color: item.isRead ? context.palette.inkMuted : null,
            background: item.isRead ? context.palette.canvas : null,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  item.title.resolve(language),
                  style: text.bodyLarge?.copyWith(
                    fontWeight: item.isRead ? FontWeight.w500 : FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  item.body.resolve(language),
                  style: text.bodyMedium?.copyWith(
                    color: context.palette.inkMuted,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _time(context, item.createdAt.toLocal()),
                  style: text.labelMedium?.copyWith(
                    color: context.palette.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          if (!item.isRead)
            Semantics(
              label: AppLocalizations.of(context).notificationsNew,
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
    );
  }

  /// The time for today, otherwise the day.
  static String _time(BuildContext context, DateTime time) {
    final MaterialLocalizations format = MaterialLocalizations.of(context);
    return DateUtils.isSameDay(time, DateTime.now())
        ? format.formatTimeOfDay(TimeOfDay.fromDateTime(time))
        : format.formatShortMonthDay(time);
  }
}
