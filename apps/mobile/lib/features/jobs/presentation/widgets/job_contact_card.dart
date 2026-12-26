import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/localization/former_user.dart';
import 'package:kaammitra_mobile/core/services/link_opener.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/indian_phone.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/job_contact.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The other person's number, and the address of the work, after accepting.
class JobContactCard extends ConsumerWidget {
  const JobContactCard({
    required this.enquiry,
    required this.isWorker,
    super.key,
  });

  final Enquiry enquiry;
  final bool isWorker;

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
    final GeoPosition? position = contact.position;
    final String place =
        ref.watch(areaByIdProvider(enquiry.areaId))?.name.resolve(language) ??
        '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          nameOrFormer(
            l10n,
            isWorker ? enquiry.customerName : enquiry.workerName,
          ),
          style: text.titleMedium,
        ),
        if (phone != null) ...<Widget>[
          Text(IndianPhone.format(phone), style: text.bodyLarge),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: l10n.contactCall,
            icon: Icons.call_outlined,
            onPressed: () => unawaited(
              _open(
                context,
                links.call(phone),
                l10n.contactNotOpened(IndianPhone.format(phone)),
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text(
          l10n.jobAddress,
          style: text.bodyMedium?.copyWith(color: AppColors.inkMuted),
        ),
        for (final String line in <String>[
          contact.line1,
          contact.landmark,
          <String>[
            place,
            contact.pincode,
          ].where((String part) => part.isNotEmpty).join(' '),
        ])
          if (line.isNotEmpty) Text(line, style: text.bodyLarge),
        if (isWorker && position != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: l10n.jobDirections,
            icon: Icons.directions_outlined,
            kind: AppButtonKind.secondary,
            onPressed: () => unawaited(
              _open(context, links.directions(position), l10n.jobNoMap),
            ),
          ),
        ],
      ],
    );
  }
}
