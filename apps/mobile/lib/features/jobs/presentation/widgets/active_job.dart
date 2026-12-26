import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/enquiry_slip.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The customer's newest open work, for the home page. Shows nothing when
/// there is none.
class ActiveJob extends ConsumerWidget {
  const ActiveJob({required this.onOpen, super.key});

  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateTime now = DateTime.now();
    final Enquiry? job =
        (ref.watch(sentEnquiriesProvider).value ?? const <Enquiry>[])
            .where(
              (Enquiry item) =>
                  item.isActiveJob ||
                  item.statusAt(now) == EnquiryStatus.pending,
            )
            .firstOrNull;
    if (job == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            AppLocalizations.of(context).homeActiveJob,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.md),
          EnquirySlip(
            enquiry: job,
            isWorker: false,
            onTap: () => onOpen(job.id),
          ),
        ],
      ),
    );
  }
}
