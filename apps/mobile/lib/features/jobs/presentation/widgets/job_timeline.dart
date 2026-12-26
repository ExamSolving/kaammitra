import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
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

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.jobHistory, style: text.titleMedium),
          for (final (String label, DateTime? time, IconData icon) in steps)
            if (time != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: Row(
                  children: <Widget>[
                    Icon(icon, size: 20, color: AppColors.inkMuted),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: Text(label, style: text.bodyLarge)),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      momentText(context, time),
                      style: text.bodyMedium?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
          if (amount != null) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            Text(
              l10n.jobAmountNoted(formatPaise(amount)),
              style: text.titleMedium,
            ),
            Text(
              l10n.jobAmountPrivate,
              style: text.bodyMedium?.copyWith(color: AppColors.inkMuted),
            ),
          ],
        ],
      ),
    );
  }
}
