import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/notifications/application/notification_providers.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the list and shows how many messages are new. Hidden for guests.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({required this.onOpen, super.key});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(currentProfileProvider) == null) {
      return const SizedBox.shrink();
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int unread = ref.watch(unreadCountProvider);
    return IconButton(
      tooltip: unread == 0
          ? l10n.notificationsTitle
          : l10n.notificationsUnread(unread),
      style: IconButton.styleFrom(
        backgroundColor: context.palette.surface,
        side: BorderSide(color: context.palette.border),
        minimumSize: const Size.square(42),
      ),
      onPressed: onOpen,
      icon: Badge(
        isLabelVisible: unread > 0,
        backgroundColor: Theme.of(context).colorScheme.error,
        label: Text(unread > 9 ? '9+' : '$unread'),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}
