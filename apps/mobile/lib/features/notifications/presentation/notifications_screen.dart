import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/session.dart';
import 'package:kaammitra_mobile/features/notifications/application/notification_providers.dart';
import 'package:kaammitra_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:kaammitra_mobile/features/notifications/presentation/widgets/notification_look.dart';
import 'package:kaammitra_mobile/features/notifications/presentation/widgets/notification_tile.dart';
import 'package:kaammitra_mobile/features/notifications/presentation/widgets/push_permission_card.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

enum _Filter { all, unread, jobs }

/// All messages, grouped by day. A swipe deletes one and can be undone; a long
/// press or the button at the top selects several.
class NotificationsScreen extends ConsumerStatefulWidget {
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
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  _Filter _filter = _Filter.all;

  /// Null while nobody selects anything.
  Set<String>? _selected;

  /// Gone from the page, but not deleted before "Undo" has disappeared.
  final Set<String> _hidden = <String>{};

  void _toggle(String id) {
    final Set<String> selected = <String>{...?_selected};
    setState(
      () => _selected = selected.remove(id)
          ? selected
          : <String>{...selected, id},
    );
  }

  void _endSelection() => setState(() => _selected = null);

  void _open(AppNotification item) {
    if (!item.isRead) {
      unawaited(ref.read(markReadProvider)(<String>[item.id]));
    }
    widget.onOpen(item);
  }

  void _markSelected(List<String> ids) {
    unawaited(ref.read(markReadProvider)(ids));
    _endSelection();
  }

  /// The message stays saved until the notice with "Undo" has gone. This also
  /// works when the person leaves the page meanwhile.
  Future<void> _deleteWithUndo(AppNotification item) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final Future<void> Function(Iterable<String>) delete = ref.read(
      deleteNotificationsProvider,
    );
    setState(() => _hidden.add(item.id));
    messenger.hideCurrentSnackBar();
    final SnackBarClosedReason reason = await messenger
        .showSnackBar(
          SnackBar(
            persist: false,
            content: Text(l10n.notificationsDeleted),
            action: SnackBarAction(label: l10n.actionUndo, onPressed: () {}),
          ),
        )
        .closed;
    if (reason == SnackBarClosedReason.action) {
      _show(<String>[item.id]);
    } else {
      await _delete(delete, <String>[item.id], messenger, l10n);
    }
  }

  Future<void> _deleteSelected(List<String> ids) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool isSure = await showConfirmDialog(
      context,
      title: ids.length == 1
          ? l10n.notificationsDeleteOneTitle
          : l10n.notificationsDeleteTitle(ids.length),
      body: l10n.notificationsDeleteBody,
      confirmLabel: l10n.notificationsDelete,
      isDestructive: true,
    );
    if (!isSure || !mounted) {
      return;
    }
    setState(() {
      _hidden.addAll(ids);
      _selected = null;
    });
    await _delete(ref.read(deleteNotificationsProvider), ids, messenger, l10n);
  }

  Future<void> _delete(
    Future<void> Function(Iterable<String>) delete,
    List<String> ids,
    ScaffoldMessengerState messenger,
    AppLocalizations l10n,
  ) async {
    try {
      await delete(ids);
    } on Object catch (error) {
      _show(ids);
      if (messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(failureMessage(l10n, error))),
        );
      }
    }
  }

  void _show(List<String> ids) {
    if (mounted) {
      setState(() => _hidden.removeAll(ids));
    }
  }

  bool _matches(AppNotification item) => switch (_filter) {
    _Filter.all => true,
    _Filter.unread => !item.isRead,
    _Filter.jobs => isJobKind(item.kind),
  };

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<AppNotification>> state = ref.watch(
      notificationsProvider,
    );
    final List<AppNotification> all = <AppNotification>[
      for (final AppNotification item
          in state.value ?? const <AppNotification>[])
        if (!_hidden.contains(item.id)) item,
    ];
    final List<AppNotification> shown = all.where(_matches).toList();
    final List<String> unread = <String>[
      for (final AppNotification item in all)
        if (!item.isRead) item.id,
    ];
    // A message can disappear while it is selected.
    final List<String>? selected = _selected == null
        ? null
        : <String>[
            for (final AppNotification item in shown)
              if (_selected!.contains(item.id)) item.id,
          ];

    return PopScope(
      canPop: selected == null,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) {
          _endSelection();
        }
      },
      child: Scaffold(
        appBar: selected == null
            ? BrandAppBar(
                title: l10n.notificationsTitle,
                onBack: widget.onBack,
                actions: <Widget>[
                  if (unread.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.done_all),
                      tooltip: l10n.notificationsMarkAll,
                      onPressed: () =>
                          unawaited(ref.read(markReadProvider)(unread)),
                    ),
                  if (shown.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.checklist),
                      tooltip: l10n.notificationsSelect,
                      onPressed: () => setState(() => _selected = <String>{}),
                    ),
                ],
              )
            : _SelectionBar(
                count: selected.length,
                isAll: selected.length == shown.length,
                onClose: _endSelection,
                onToggleAll: () => setState(
                  () => _selected = selected.length == shown.length
                      ? <String>{}
                      : <String>{
                          for (final AppNotification item in shown) item.id,
                        },
                ),
              ),
        bottomNavigationBar: selected == null
            ? null
            : _SelectionActions(
                onMarkRead: selected.any(unread.contains)
                    ? () => _markSelected(selected)
                    : null,
                onDelete: selected.isEmpty
                    ? null
                    : () => unawaited(_deleteSelected(selected)),
              ),
        body: ref.watch(sessionProvider) is GuestSession
            ? MessageView(
                icon: Icons.notifications_outlined,
                message: l10n.notificationsGuest,
                actionLabel: l10n.accountSignIn,
                onAction: widget.onSignIn,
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
                data: (_) => _list(l10n, all, shown, unread.length, selected),
              ),
      ),
    );
  }

  Widget _list(
    AppLocalizations l10n,
    List<AppNotification> all,
    List<AppNotification> shown,
    int unread,
    List<String>? selected,
  ) {
    final DateTime now = DateTime.now();
    String group(AppNotification item) {
      final DateTime day = item.createdAt.toLocal();
      return DateUtils.isSameDay(day, now)
          ? l10n.dayToday
          : DateUtils.isSameDay(day, DateUtils.addDaysToDate(now, -1))
          ? l10n.notificationsYesterday
          : l10n.notificationsEarlier;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xs,
        AppSpacing.screen,
        AppSpacing.xl,
      ),
      children: <Widget>[
        if (selected == null) ...<Widget>[
          const PushPermissionCard(),
          if (all.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Wrap(
                spacing: AppSpacing.sm,
                children: <Widget>[
                  for (final (_Filter filter, String label)
                      in <(_Filter, String)>[
                        (_Filter.all, l10n.notificationsAll),
                        (
                          _Filter.unread,
                          unread == 0
                              ? l10n.notificationsUnreadFilter
                              : '${l10n.notificationsUnreadFilter} ($unread)',
                        ),
                        (_Filter.jobs, l10n.notificationsJobs),
                      ])
                    ChoiceChip(
                      label: Text(label),
                      selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                ],
              ),
            ),
        ],
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xl),
            child: MessageView(
              icon: _filter == _Filter.unread && all.isNotEmpty
                  ? Icons.done_all
                  : Icons.notifications_outlined,
              message: all.isEmpty || _filter == _Filter.all
                  ? l10n.notificationsEmpty
                  : _filter == _Filter.unread
                  ? l10n.notificationsUnreadEmpty
                  : l10n.notificationsJobsEmpty,
            ),
          ),
        for (final (int index, AppNotification item)
            in shown.indexed) ...<Widget>[
          if (index == 0 || group(item) != group(shown[index - 1]))
            Padding(
              padding: EdgeInsets.only(
                top: index == 0 ? 0 : AppSpacing.md,
                bottom: AppSpacing.sm,
              ),
              child: Semantics(
                header: true,
                child: Text(
                  group(item),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: context.palette.inkMuted,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: NotificationTile(
              key: ValueKey<String>(item.id),
              item: item,
              now: now,
              isSelected: selected?.contains(item.id),
              onTap: () => selected == null ? _open(item) : _toggle(item.id),
              onLongPress: () => _toggle(item.id),
              onDelete: () => unawaited(_deleteWithUndo(item)),
            ),
          ),
        ],
      ],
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

/// Takes the place of the title while messages are selected.
class _SelectionBar extends StatelessWidget implements PreferredSizeWidget {
  const _SelectionBar({
    required this.count,
    required this.isAll,
    required this.onClose,
    required this.onToggleAll,
  });

  final int count;
  final bool isAll;
  final VoidCallback onClose;
  final VoidCallback onToggleAll;

  @override
  Size get preferredSize => const BrandAppBar().preferredSize;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return AppBar(
      toolbarHeight: preferredSize.height,
      leading: IconButton(
        icon: const Icon(Icons.close),
        tooltip: l10n.actionClose,
        onPressed: onClose,
      ),
      titleSpacing: 0,
      title: Semantics(
        liveRegion: true,
        child: Text(
          l10n.notificationsSelected(count),
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontSize: 18),
        ),
      ),
      actions: <Widget>[
        IconButton(
          icon: Icon(isAll ? Icons.deselect : Icons.select_all),
          tooltip: isAll
              ? l10n.notificationsSelectNone
              : l10n.notificationsSelectAll,
          onPressed: onToggleAll,
        ),
        const SizedBox(width: AppSpacing.sm),
      ],
    );
  }
}

class _SelectionActions extends StatelessWidget {
  const _SelectionActions({required this.onMarkRead, required this.onDelete});

  final VoidCallback? onMarkRead;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.surface,
        boxShadow: context.palette.barShadow,
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: <Widget>[
            Expanded(
              child: AppButton(
                label: l10n.notificationsMarkRead,
                kind: AppButtonKind.secondary,
                onPressed: onMarkRead,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppButton(
                label: l10n.notificationsDelete,
                kind: AppButtonKind.destructive,
                icon: Icons.delete_outline,
                onPressed: onDelete,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
