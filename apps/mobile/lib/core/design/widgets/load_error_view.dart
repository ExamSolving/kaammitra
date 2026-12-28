import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/services/connection_service.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Something could not be loaded. Without internet it says so, and it tries
/// again by itself as soon as the phone is connected.
class LoadErrorView extends ConsumerWidget {
  const LoadErrorView({
    required this.message,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    ref.listen<bool>(isOnlineProvider, (bool? before, bool isOnline) {
      if (isOnline) {
        onAction?.call();
      }
    });
    final bool isOnline = ref.watch(isOnlineProvider);
    return MessageView(
      icon: isOnline ? Icons.cloud_off_outlined : Icons.wifi_off,
      title: isOnline ? null : l10n.offlineTitle,
      message: isOnline ? message : l10n.offlineBody,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }
}
