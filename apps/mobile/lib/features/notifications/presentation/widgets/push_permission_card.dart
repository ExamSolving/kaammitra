import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/services/push_service.dart';
import 'package:kaammitra_mobile/features/notifications/application/notification_providers.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Explains why messages on the phone help, before Android asks. Shows nothing
/// once they are allowed.
class PushPermissionCard extends ConsumerStatefulWidget {
  const PushPermissionCard({super.key});

  @override
  ConsumerState<PushPermissionCard> createState() => _PushPermissionCardState();
}

class _PushPermissionCardState extends ConsumerState<PushPermissionCard> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // The person may come back from the phone's settings.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(pushAllowedProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _turnOn() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final PushService push = ref.read(pushServiceProvider);
    final bool isAllowed = await push.requestPermission();
    if (!mounted) {
      return;
    }
    ref.invalidate(pushAllowedProvider);
    if (isAllowed) {
      return;
    }
    final bool openSettings = await showConfirmDialog(
      context,
      title: l10n.pushOffTitle,
      body: l10n.pushOffBody,
      confirmLabel: l10n.pushOffAction,
    );
    if (openSettings) {
      await push.openPhoneSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(pushAllowedProvider).value ?? true) {
      return const SizedBox.shrink();
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const IconBadge(
                  icon: Icons.notifications_active_outlined,
                  size: 44,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(l10n.pushCardTitle, style: text.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.pushCardBody,
              style: text.bodyMedium?.copyWith(color: context.palette.inkMuted),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: l10n.pushCardAction,
              onPressed: () => unawaited(_turnOn()),
            ),
          ],
        ),
      ),
    );
  }
}
