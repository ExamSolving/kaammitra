import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/utils/money.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/job_texts.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// What has happened so far, and the amount that was noted.
class JobTimeline extends StatelessWidget {
  const JobTimeline({required this.booking, super.key});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final int? amount = booking.finalAmountPaise;
    final List<(String, DateTime?, IconData)> steps =
        <(String, DateTime?, IconData)>[
          (l10n.stepAgreed, booking.agreedAt, Icons.check),
          (l10n.stepStarted, booking.startedAt, Icons.handyman),
          (l10n.stepDone, booking.doneAt, Icons.build_circle_outlined),
          (l10n.stepDisputed, booking.disputedAt, Icons.error_outline),
          (l10n.stepCompleted, booking.completedAt, Icons.done_all),
          (l10n.stepCancelled, booking.cancelledAt, Icons.close),
        ];

    final List<(String, DateTime?, IconData)> done = steps
        .where(((String, DateTime?, IconData) step) => step.$2 != null)
        .toList();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.jobHistory, style: text.titleMedium),
          const SizedBox(height: AppSpacing.md),
          for (final (int index, (String, DateTime?, IconData) step)
              in done.indexed)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Column(
                    children: <Widget>[
                      IconBadge(icon: step.$3, size: 32),
                      if (index < done.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            color: context.palette.border,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            step.$1,
                            style: text.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            momentText(context, step.$2!),
                            style: text.bodyMedium?.copyWith(
                              color: context.palette.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (amount != null) ...<Widget>[
            const Divider(),
            const SizedBox(height: AppSpacing.md),
            Text(
              l10n.jobAmountNoted(formatPaise(amount)),
              style: text.titleMedium,
            ),
            Text(
              l10n.jobAmountPrivate,
              style: text.bodyMedium?.copyWith(color: context.palette.inkMuted),
            ),
          ],
        ],
      ),
    );
  }
}
