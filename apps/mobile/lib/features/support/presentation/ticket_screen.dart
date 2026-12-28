import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/support/application/support_providers.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/support_ticket.dart';
import 'package:kaammitra_mobile/features/support/domain/repositories/support_repository.dart';
import 'package:kaammitra_mobile/features/support/presentation/support_texts.dart';
import 'package:kaammitra_mobile/features/support/presentation/widgets/request_ids.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// One question with every answer.
class TicketScreen extends ConsumerStatefulWidget {
  const TicketScreen({required this.ticketId, required this.onBack, super.key});

  final String ticketId;
  final VoidCallback onBack;

  @override
  ConsumerState<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends ConsumerState<TicketScreen> {
  final TextEditingController _text = TextEditingController();
  final RequestIds _requests = RequestIds();
  bool _isBusy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<void> Function(SupportRepository support) action,
  ) async {
    setState(() {
      _isBusy = true;
      _error = null;
    });
    String? problem;
    try {
      await action(ref.read(supportRepositoryProvider));
      _text.clear();
    } on Object catch (error) {
      if (mounted) {
        problem = supportFailureMessage(AppLocalizations.of(context), error);
      }
    }
    if (mounted) {
      setState(() {
        _isBusy = false;
        _error = problem;
      });
    }
  }

  void _reply() {
    final String text = _text.text.trim();
    if (text.length < 2) {
      setState(() => _error = AppLocalizations.of(context).supportTextMissing);
      return;
    }
    unawaited(
      _run(
        (SupportRepository support) => support.reply(
          widget.ticketId,
          text,
          requestId: _requests.forContent(text),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<SupportTicket>> state = ref.watch(ticketsProvider);
    final SupportTicket? ticket = state.value
        ?.where((SupportTicket item) => item.id == widget.ticketId)
        .firstOrNull;
    final Object? error = state.error;
    return Scaffold(
      appBar: BrandAppBar(
        title: ticket?.number ?? l10n.supportTitle,
        onBack: widget.onBack,
      ),
      body: ticket != null
          ? _content(l10n, ticket)
          : state.isLoading && error == null
          ? const Padding(
              padding: EdgeInsets.all(AppSpacing.screen),
              child: SkeletonGroup(child: Skeleton(height: 160)),
            )
          : MessageView(
              icon: Icons.forum_outlined,
              message: error == null
                  ? l10n.reportGone
                  : failureMessage(l10n, error),
              actionLabel: l10n.actionBack,
              onAction: widget.onBack,
            ),
    );
  }

  Widget _content(AppLocalizations l10n, SupportTicket ticket) {
    final TextTheme text = Theme.of(context).textTheme;
    final AsyncValue<List<SupportMessage>> messages = ref.watch(
      ticketMessagesProvider(ticket.id),
    );
    final Object? failure = messages.error;
    return PageScroll(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xs,
        AppSpacing.screen,
        AppSpacing.xl,
      ),
      children: <Widget>[
        Text(categoryText(l10n, ticket.category), style: text.titleLarge),
        const SizedBox(height: AppSpacing.xs),
        Align(
          alignment: Alignment.centerLeft,
          child: StatusPill(
            label: ticketStatusText(l10n, ticket.status),
            color: context.palette.primary,
            background: context.palette.primarySoft,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (failure != null) FieldError(failureMessage(l10n, failure)),
        for (final SupportMessage message
            in messages.value ?? const <SupportMessage>[])
          _Bubble(message: message),
        const SizedBox(height: AppSpacing.md),
        if (ticket.isClosed)
          NoticeBox(
            icon: Icons.task_alt,
            tone: NoticeTone.success,
            message: l10n.supportIsClosed,
          )
        else ...<Widget>[
          AppTextField(
            label: l10n.supportReply,
            controller: _text,
            maxLines: 3,
            maxLength: SupportRules.maxText,
            error: _error,
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: l10n.supportReplySend,
            isLoading: _isBusy,
            onPressed: _reply,
          ),
          AppButton(
            label: l10n.supportSolved,
            kind: AppButtonKind.text,
            onPressed: _isBusy
                ? null
                : () => unawaited(
                    _run(
                      (SupportRepository support) => support.close(ticket.id),
                    ),
                  ),
          ),
        ],
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final SupportMessage message;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final DateTime at = message.at.toLocal();
    return Align(
      alignment: message.isFromTeam
          ? Alignment.centerLeft
          : Alignment.centerRight,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 280),
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: message.isFromTeam
              ? context.palette.surface
              : Theme.of(context).colorScheme.primaryContainer,
          // The corner towards the speaker is sharp.
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(AppRadius.card),
            topRight: const Radius.circular(AppRadius.card),
            bottomLeft: Radius.circular(
              message.isFromTeam ? 4 : AppRadius.card,
            ),
            bottomRight: Radius.circular(
              message.isFromTeam ? AppRadius.card : 4,
            ),
          ),
          border: Border.all(color: context.palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '${message.isFromTeam ? l10n.supportTeam : l10n.supportYou} · '
              '${MaterialLocalizations.of(context).formatShortMonthDay(at)}, '
              '${TimeOfDay.fromDateTime(at).format(context)}',
              style: text.labelMedium?.copyWith(
                color: context.palette.inkMuted,
              ),
            ),
            Text(message.text, style: text.bodyLarge),
          ],
        ),
      ),
    );
  }
}
