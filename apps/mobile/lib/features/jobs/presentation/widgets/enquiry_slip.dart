import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/job_slip.dart';
import 'package:kaammitra_mobile/core/localization/former_user.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/catalogue/presentation/service_look.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/job_texts.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The name of a service in the language of the app. Empty while loading.
String serviceNameOf(WidgetRef ref, BuildContext context, String serviceId) =>
    (ref.watch(activeServicesProvider).value ?? const <ServiceCategory>[])
        .where((ServiceCategory service) => service.id == serviceId)
        .firstOrNull
        ?.name
        .resolve(Localizations.localeOf(context).languageCode) ??
    '';

/// The same slip for both sides; only the other person's name differs.
class EnquirySlip extends ConsumerWidget {
  const EnquirySlip({
    required this.enquiry,
    required this.isWorker,
    this.onTap,
    super.key,
  });

  final Enquiry enquiry;
  final bool isWorker;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String place =
        ref
            .watch(areaByIdProvider(enquiry.areaId))
            ?.name
            .resolve(Localizations.localeOf(context).languageCode) ??
        '';
    final ServiceLook look = ServiceLook.of(
      (ref.watch(activeServicesProvider).value ?? const <ServiceCategory>[])
              .where((ServiceCategory item) => item.id == enquiry.serviceId)
              .firstOrNull
              ?.iconKey ??
          '',
      context.palette,
    );
    return JobSlip(
      icon: look.icon,
      iconColor: look.color,
      iconBackground: look.background,
      number: enquiry.number,
      status: slipStatus(enquiry),
      statusLabel: statusText(l10n, enquiry, isWorker: isWorker),
      service: serviceNameOf(ref, context, enquiry.serviceId),
      person: isWorker
          ? <String>[
              nameOrFormer(l10n, enquiry.customerName),
              place,
            ].where((String part) => part.isNotEmpty).join(' · ')
          : nameOrFormer(l10n, enquiry.workerName),
      timeText: whenText(context, enquiry),
      onTap: onTap,
    );
  }
}
