import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/services/link_opener.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/indian_phone.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/discovery/application/discovery_providers.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/worker_details.dart';
import 'package:kaammitra_mobile/features/support/application/support_providers.dart';
import 'package:kaammitra_mobile/features/support/presentation/widgets/unblock_button.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Enquiry, call and WhatsApp, always visible at the bottom of a worker's page.
class ContactBar extends ConsumerStatefulWidget {
  const ContactBar({
    required this.worker,
    required this.serviceName,
    required this.onSignIn,
    required this.onEnquire,
    super.key,
  });

  final ListedWorker worker;

  /// Goes into the first WhatsApp message.
  final String serviceName;

  /// Guests sign in first and come back to this worker.
  final VoidCallback onSignIn;
  final VoidCallback onEnquire;

  @override
  ConsumerState<ContactBar> createState() => _ContactBarState();
}

class _ContactBarState extends ConsumerState<ContactBar> {
  ContactChannel? _busy;

  Future<void> _contact(ContactChannel channel) async {
    if (ref.read(currentProfileProvider) == null) {
      widget.onSignIn();
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final LinkOpener links = ref.read(linkOpenerProvider);
    setState(() => _busy = channel);
    String? problem;
    try {
      final WorkerContact contact = await ref
          .read(discoveryRepositoryProvider)
          .getContact(widget.worker.id, channel);
      final String phone = switch (channel) {
        ContactChannel.call => contact.phone,
        ContactChannel.whatsapp => contact.whatsappPhone ?? contact.phone,
      };
      final bool isOpen = switch (channel) {
        ContactChannel.call => await links.call(phone),
        ContactChannel.whatsapp => await links.whatsapp(
          phone,
          text: l10n.contactMessage(widget.serviceName),
        ),
      };
      problem = isOpen
          ? null
          : l10n.contactNotOpened(IndianPhone.format(phone));
    } on TooManyRequestsFailure {
      problem = l10n.contactLimit;
    } on DataFailure {
      problem = l10n.findWorkerGone;
    } on Object catch (error) {
      problem = failureMessage(l10n, error);
    }
    if (!mounted) {
      return;
    }
    setState(() => _busy = null);
    if (problem != null) {
      showNotice(context, problem);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextStyle? note = Theme.of(
      context,
    ).textTheme.labelMedium?.copyWith(color: AppColors.inkMuted);
    final bool isOwn = ref.watch(
      currentProfileProvider.select(
        (UserProfile? profile) => profile?.uid == widget.worker.id,
      ),
    );

    final bool isBlocked = ref
        .watch(blockedIdsProvider)
        .contains(widget.worker.id);

    Widget button(ContactChannel channel, String label, IconData icon) =>
        Expanded(
          child: AppButton(
            label: label,
            icon: icon,
            kind: AppButtonKind.secondary,
            isLoading: _busy == channel,
            onPressed: _busy == null
                ? () => unawaited(_contact(channel))
                : null,
          ),
        );

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screen,
          vertical: AppSpacing.sm,
        ),
        child: isOwn
            ? Center(heightFactor: 1, child: Text(l10n.contactOwn, style: note))
            : isBlocked
            ? Row(
                children: <Widget>[
                  Expanded(child: Text(l10n.blockedWorker)),
                  UnblockButton(personId: widget.worker.id),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AppButton(
                    label: l10n.enquirySend,
                    icon: Icons.receipt_long_outlined,
                    onPressed: ref.watch(currentProfileProvider) == null
                        ? widget.onSignIn
                        : widget.onEnquire,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: <Widget>[
                      button(
                        ContactChannel.call,
                        l10n.contactCall,
                        Icons.call_outlined,
                      ),
                      if (widget.worker.hasWhatsapp) ...<Widget>[
                        const SizedBox(width: AppSpacing.md),
                        button(
                          ContactChannel.whatsapp,
                          l10n.contactWhatsapp,
                          Icons.chat_outlined,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    l10n.contactNote,
                    textAlign: TextAlign.center,
                    style: note,
                  ),
                ],
              ),
      ),
    );
  }
}
