import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/list_rows.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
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
      body: PageScroll(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.xs,
          AppSpacing.screen,
          AppSpacing.xl,
        ),
        children: <Widget>[
          AppCard(
            child: Column(
              children: <Widget>[
                NoticeBox(
                  icon: Icons.emergency_outlined,
                  tone: NoticeTone.error,
                  message: l10n.reportEmergency,
                ),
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
          SectionHeader(l10n.helpQuestions),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: <Widget>[
                for (final (int index, (String, String) item)
                    in <(String, String)>[
                      (l10n.faqPriceQ, l10n.faqPriceA),
                      (l10n.faqSafeQ, l10n.faqSafeA),
                      (l10n.faqProblemQ, l10n.faqProblemA),
                      (l10n.faqWorkerQ, l10n.faqWorkerA),
                      (l10n.faqNumberQ, l10n.faqNumberA),
                    ].indexed) ...<Widget>[
                  if (index > 0)
                    const Divider(
                      indent: AppSpacing.screen,
                      endIndent: AppSpacing.screen,
                    ),
                  ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screen,
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(
                      AppSpacing.screen,
                      0,
                      AppSpacing.screen,
                      AppSpacing.screen,
                    ),
                    expandedAlignment: Alignment.centerLeft,
                    shape: const Border(),
                    title: Text(
                      item.$1,
                      style: text.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    children: <Widget>[
                      Text(
                        item.$2,
                        style: text.bodyMedium?.copyWith(
                          color: context.palette.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (isSignedIn) ...<Widget>[
            gap,
            _Tickets(onAsk: onAsk, onOpen: onOpenTicket),
            gap,
            RowGroup(
              children: <Widget>[
                AppRow(
                  icon: Icons.block,
                  label: l10n.blockedTitle,
                  onTap: onOpenBlocked,
                ),
                AppRow(
                  icon: Icons.delete_outline,
                  color: context.palette.error,
                  background: context.palette.errorSoft,
                  label: l10n.deleteAccount,
                  onTap: onDeleteAccount,
                ),
              ],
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
        SectionHeader(l10n.supportTitle),
        if (error != null) FieldError(failureMessage(l10n, error)),
        for (final SupportTicket ticket
            in state.value ?? const <SupportTicket>[])
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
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
                    style: text.bodyMedium?.copyWith(
                      color: context.palette.inkMuted,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  StatusPill(
                    label: ticketStatusText(l10n, ticket.status),
                    color: ticket.status == SupportStatus.waitingUser
                        ? context.palette.success
                        : context.palette.inkMuted,
                    background: ticket.status == SupportStatus.waitingUser
                        ? context.palette.successSoft
                        : context.palette.canvas,
                  ),
                ],
              ),
            ),
          ),
        AppButton(
          label: l10n.supportAsk,
          icon: Icons.chat_bubble_outline,
          onPressed: onAsk,
        ),
      ],
    );
  }
}
