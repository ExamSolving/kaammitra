import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/localization/former_user.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/jobs/application/location_share.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/live_location.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The customer lets the worker see where to go. Off until it is tapped.
class ShareLocationCard extends ConsumerStatefulWidget {
  const ShareLocationCard({required this.enquiry, super.key});

  final Enquiry enquiry;

  @override
  ConsumerState<ShareLocationCard> createState() => _ShareLocationCardState();
}

class _ShareLocationCardState extends ConsumerState<ShareLocationCard> {
  bool _isBusy = false;
  bool _hasResumed = false;
  Object? _failure;

  Future<void> _run(Future<void> Function() work) async {
    setState(() {
      _isBusy = true;
      _failure = null;
    });
    Object? failure;
    try {
      await work();
    } on Object catch (error) {
      failure = error;
    }
    if (mounted) {
      setState(() {
        _isBusy = false;
        _failure = failure;
      });
    }
  }

  /// The app was closed while sharing: go on with the time that is left.
  void _resume(LiveLocation live) {
    if (_hasResumed || ref.read(locationShareProvider) == widget.enquiry.id) {
      return;
    }
    _hasResumed = true;
    unawaited(
      ref
          .read(locationShareProvider.notifier)
          .start(widget.enquiry, until: live.until)
          .catchError((Object _) {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final String id = widget.enquiry.id;
    ref.watch(locationShareProvider);
    ref.listen(liveLocationProvider(id), (
      AsyncValue<LiveLocation?>? before,
      AsyncValue<LiveLocation?> after,
    ) {
      final LiveLocation? live = after.value;
      if (before?.value == null &&
          !_isBusy &&
          live != null &&
          live.isSharedAt(DateTime.now())) {
        _resume(live);
      }
    });
    final LiveLocation? live = ref.watch(liveLocationProvider(id)).value;
    final bool isShared = live != null && live.isSharedAt(DateTime.now());
    final String name = nameOrFormer(l10n, widget.enquiry.workerName);
    final Object? failure = _failure;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const IconBadge(icon: Icons.share_location, size: 42),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(l10n.shareTitle(name), style: text.titleMedium),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (isShared)
            Semantics(
              liveRegion: true,
              child: NoticeBox(
                icon: Icons.my_location,
                tone: NoticeTone.success,
                message: l10n.shareOn(
                  name,
                  TimeOfDay.fromDateTime(live.until).format(context),
                ),
              ),
            )
          else
            Text(
              l10n.shareBody(name),
              style: text.bodyMedium?.copyWith(color: context.palette.inkMuted),
            ),
          if (failure != null)
            FieldError(
              failure is LocationDeniedFailure ||
                      failure is LocationUnavailableFailure
                  ? l10n.errorLocationInexact
                  : failureMessage(l10n, failure),
            ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: isShared ? l10n.shareStop : l10n.shareStart,
            icon: isShared ? Icons.location_off_outlined : Icons.near_me,
            kind: isShared ? AppButtonKind.secondary : AppButtonKind.primary,
            isLoading: _isBusy,
            onPressed: () => unawaited(
              _run(() {
                final LocationShare share = ref.read(
                  locationShareProvider.notifier,
                );
                return isShared ? share.stop(id) : share.start(widget.enquiry);
              }),
            ),
          ),
        ],
      ),
    );
  }
}
