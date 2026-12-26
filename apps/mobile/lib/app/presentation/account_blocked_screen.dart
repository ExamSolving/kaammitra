import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/app/presentation/status_screen.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Says why staff stopped the account, for how long, and whom to call.
class AccountBlockedScreen extends ConsumerWidget {
  const AccountBlockedScreen({required this.onOpenHelp, super.key});

  final VoidCallback onOpenHelp;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AccountBlock? block = ref.watch(currentProfileProvider)?.block;
    final DateTime? until = block?.until;
    return StatusScreen(
      icon: Icons.pause_circle_outline,
      message: <String>[
        l10n.errorAccountBlocked,
        if (block != null) _reason(l10n, block.reason),
        if (until != null)
          l10n.accountBlockedUntil(
            MaterialLocalizations.of(context).formatMediumDate(until.toLocal()),
          ),
      ].join('\n\n'),
      actionLabel: l10n.accountSignOut,
      onAction: () => unawaited(ref.read(signOutProvider)()),
      otherLabel: l10n.helpTitle,
      onOther: onOpenHelp,
    );
  }

  static String _reason(AppLocalizations l10n, BlockReason reason) =>
      switch (reason) {
        BlockReason.falseEnquiries => l10n.accountBlockedFalse,
        BlockReason.abuse => l10n.accountBlockedAbuse,
        BlockReason.noShow => l10n.accountBlockedNoShow,
        BlockReason.fraud => l10n.accountBlockedFraud,
        BlockReason.other => l10n.accountBlockedOther,
      };
}
