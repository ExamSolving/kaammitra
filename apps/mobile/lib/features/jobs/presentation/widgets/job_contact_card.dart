import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_avatar.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/list_rows.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/localization/former_user.dart';
import 'package:kaammitra_mobile/core/services/link_opener.dart';
import 'package:kaammitra_mobile/core/services/place_map.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/indian_phone.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/job_contact.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/live_location.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The other person's number, and the address of the work, after accepting.
class JobContactCard extends ConsumerWidget {
  const JobContactCard({
    required this.enquiry,
    required this.isWorker,
    this.needsWay = false,
    this.onOpenMap,
    super.key,
  });

  final Enquiry enquiry;
  final bool isWorker;

  /// The worker still has to go there, so a live position matters.
  final bool needsWay;
  final VoidCallback? onOpenMap;

  Future<void> _open(
    BuildContext context,
    Future<bool> action,
    String fallback,
  ) async {
    if (!await action && context.mounted) {
      showNotice(context, fallback);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return AppCard(
      child: ref
          .watch(jobContactProvider(enquiry.id))
          .when(
            skipLoadingOnReload: true,
            loading: () => const SkeletonGroup(child: Skeleton(height: 120)),
            error: (Object error, StackTrace stack) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(failureMessage(l10n, error)),
                AppButton(
                  label: l10n.actionRetry,
                  kind: AppButtonKind.text,
                  onPressed: () =>
                      ref.invalidate(jobContactProvider(enquiry.id)),
                ),
              ],
            ),
            data: (JobContact? contact) => contact == null
                ? Text(l10n.jobContactGone)
                : _content(context, ref, contact),
          ),
    );
  }

  Widget _content(BuildContext context, WidgetRef ref, JobContact contact) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final LinkOpener links = ref.watch(linkOpenerProvider);
    final String language = Localizations.localeOf(context).languageCode;
    final String? phone = isWorker
        ? contact.customerPhone
        : contact.workerPhone;
    final LiveLocation? shared = isWorker && needsWay
        ? ref.watch(liveLocationProvider(enquiry.id)).value
        : null;
    final LiveLocation? live =
        shared != null && shared.isSharedAt(DateTime.now()) ? shared : null;
    final GeoPosition? position = live?.position ?? contact.position;
    final bool hasMap =
        needsWay && onOpenMap != null && ref.watch(placeMapProvider) != null;
    final String place =
        ref.watch(areaByIdProvider(enquiry.areaId))?.name.resolve(language) ??
        '';

    final String name = nameOrFormer(
      l10n,
      isWorker ? enquiry.customerName : enquiry.workerName,
    );
    final String address = <String>[
      contact.line1,
      contact.landmark,
      <String>[
        place,
        contact.pincode,
      ].where((String part) => part.isNotEmpty).join(' '),
    ].where((String line) => line.isNotEmpty).join('\n');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            AppAvatar(name: name),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(name, style: text.titleMedium),
                  if (phone != null)
                    Text(
                      IndianPhone.format(phone),
                      style: text.bodyMedium?.copyWith(
                        color: context.palette.inkMuted,
                      ),
                    ),
                ],
              ),
            ),
            if (phone != null)
              AppButton(
                label: l10n.contactCall,
                icon: Icons.call,
                isExpanded: false,
                onPressed: () => unawaited(
                  _open(
                    context,
                    links.call(phone),
                    l10n.contactNotOpened(IndianPhone.format(phone)),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        const Divider(),
        const SizedBox(height: AppSpacing.xs),
        InfoRow(
          icon: Icons.location_on_outlined,
          label: l10n.jobAddress,
          value: address,
        ),
        if (isWorker && position != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          if (live != null) ...<Widget>[
            StatusPill(
              icon: Icons.my_location,
              label:
                  '${l10n.mapLive} · '
                  '${l10n.mapUpdated(TimeOfDay.fromDateTime(live.updatedAt).format(context))}',
              color: context.palette.success,
              background: context.palette.successSoft,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (hasMap) ...<Widget>[
            AppButton(
              label: l10n.mapOpen,
              icon: Icons.map_outlined,
              onPressed: onOpenMap,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppButton(
            label: l10n.jobDirections,
            icon: Icons.directions_outlined,
            kind: AppButtonKind.secondary,
            onPressed: () => unawaited(
              _open(context, links.directions(position), l10n.jobNoMap),
            ),
          ),
        ],
        if (isWorker && needsWay && position == null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          NoticeBox(
            icon: Icons.location_searching,
            tone: NoticeTone.neutral,
            message: l10n.mapNone,
          ),
        ],
      ],
    );
  }
}
