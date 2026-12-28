import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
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
    ).textTheme.labelMedium?.copyWith(color: context.palette.inkMuted);
    final bool isOwn = ref.watch(
      currentProfileProvider.select(
        (UserProfile? profile) => profile?.uid == widget.worker.id,
      ),
    );

    final bool isBlocked = ref
        .watch(blockedIdsProvider)
        .contains(widget.worker.id);

    if (isOwn || isBlocked) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Flexible(
            child: Text(
              isOwn ? l10n.contactOwn : l10n.blockedWorker,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          if (isBlocked) UnblockButton(personId: widget.worker.id),
        ],
      );
    }
    Widget channel(ContactChannel channel, String label, IconData icon) =>
        _ChannelButton(
          label: label,
          icon: icon,
          isLoading: _busy == channel,
          onPressed: _busy == null ? () => unawaited(_contact(channel)) : null,
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            channel(ContactChannel.call, l10n.contactCall, Icons.call),
            const SizedBox(width: AppSpacing.sm),
            if (widget.worker.hasWhatsapp) ...<Widget>[
              channel(
                ContactChannel.whatsapp,
                l10n.contactWhatsapp,
                Icons.chat,
              ),
              const SizedBox(width: AppSpacing.sm),
            ],
            Expanded(
              child: AppButton(
                label: l10n.enquirySend,
                onPressed: ref.watch(currentProfileProvider) == null
                    ? widget.onSignIn
                    : widget.onEnquire,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(l10n.contactNote, textAlign: TextAlign.center, style: note),
      ],
    );
  }
}

/// Small button with its symbol above the word.
class _ChannelButton extends StatelessWidget {
  const _ChannelButton({
    required this.label,
    required this.icon,
    required this.isLoading,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool isLoading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: 72,
      height: AppSizes.button,
      child: Material(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.button),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: isLoading ? null : onPressed,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (isLoading)
                  const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Icon(icon, size: 21, color: colors.primary),
                // Never wider than the button, however large the text is.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      textScaler: TextScaler.noScaling,
                      style: Theme.of(
                        context,
                      ).textTheme.labelMedium?.copyWith(color: colors.primary),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
