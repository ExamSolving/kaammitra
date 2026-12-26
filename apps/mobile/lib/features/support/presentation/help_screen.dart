import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/services/link_opener.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/indian_phone.dart';
import 'package:kaammitra_mobile/features/support/application/support_providers.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/support_ticket.dart';
import 'package:kaammitra_mobile/features/support/presentation/support_texts.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Answers, the own questions, blocked people and account deletion.
class HelpScreen extends ConsumerWidget {
  const HelpScreen({
    required this.onAsk,
    required this.onOpenTicket,
    required this.onOpenBlocked,
    required this.onDeleteAccount,
    required this.onBack,
    super.key,
  });

  final VoidCallback onAsk;
  final ValueChanged<String> onOpenTicket;
  final VoidCallback onOpenBlocked;
  final VoidCallback onDeleteAccount;
  final VoidCallback onBack;

  static Future<void> _call(
    BuildContext context,
    WidgetRef ref,
    String phone,
  ) async {
    if (!await ref.read(linkOpenerProvider).call(phone) && context.mounted) {
      showNotice(
        context,
        AppLocalizations.of(
          context,
        ).contactNotOpened(IndianPhone.format(phone)),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final String? phone = ref.watch(
      appConfigProvider.select((AppConfig config) => config.supportPhone),
    );
    // During a hold only the answers and the call are left.
    final bool isSignedIn =
        ref.watch(currentProfileProvider)?.isActive ?? false;
    const Widget gap = SizedBox(height: AppSpacing.xl);

    return Scaffold(
      appBar: BrandAppBar(title: l10n.helpTitle, onBack: onBack),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: <Widget>[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(l10n.reportEmergency, style: text.titleMedium),
                if (phone != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: l10n.helpCall,
                    icon: Icons.call_outlined,
                    kind: AppButtonKind.secondary,
                    onPressed: () => unawaited(_call(context, ref, phone)),
                  ),
                ],
              ],
            ),
          ),
          gap,
          Text(l10n.helpQuestions, style: text.titleLarge),
          for (final (String question, String answer) in <(String, String)>[
            (l10n.faqPriceQ, l10n.faqPriceA),
            (l10n.faqSafeQ, l10n.faqSafeA),
            (l10n.faqProblemQ, l10n.faqProblemA),
            (l10n.faqWorkerQ, l10n.faqWorkerA),
            (l10n.faqNumberQ, l10n.faqNumberA),
          ])
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: AppSpacing.md),
              expandedAlignment: Alignment.centerLeft,
              shape: const Border(),
              title: Text(question, style: text.bodyLarge),
              children: <Widget>[Text(answer, style: text.bodyMedium)],
            ),
          if (isSignedIn) ...<Widget>[
            gap,
            _Tickets(onAsk: onAsk, onOpen: onOpenTicket),
            gap,
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  _Row(
                    icon: Icons.block,
                    label: l10n.blockedTitle,
                    onTap: onOpenBlocked,
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  _Row(
                    icon: Icons.delete_outline,
                    label: l10n.deleteAccount,
                    onTap: onDeleteAccount,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Tickets extends ConsumerWidget {
  const _Tickets({required this.onAsk, required this.onOpen});

  final VoidCallback onAsk;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final AsyncValue<List<SupportTicket>> state = ref.watch(ticketsProvider);
    final Object? error = state.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(l10n.supportTitle, style: text.titleLarge),
        if (error != null) FieldError(failureMessage(l10n, error)),
        for (final SupportTicket ticket
            in state.value ?? const <SupportTicket>[])
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: AppCard(
              onTap: () => onOpen(ticket.id),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${ticket.number} · '
                    '${categoryText(l10n, ticket.category)}',
                    style: text.titleMedium,
                  ),
                  Text(
                    ticket.firstText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    ticketStatusText(l10n, ticket.status),
                    style: text.bodyMedium?.copyWith(
                      color: ticket.status == SupportStatus.waitingUser
                          ? AppColors.success
                          : AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        AppButton(label: l10n.supportAsk, onPressed: onAsk),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    minTileHeight: 56,
    leading: Icon(icon, color: AppColors.inkMuted),
    title: Text(label, style: Theme.of(context).textTheme.bodyLarge),
    trailing: const Icon(Icons.chevron_right, color: AppColors.inkMuted),
    onTap: onTap,
  );
}
