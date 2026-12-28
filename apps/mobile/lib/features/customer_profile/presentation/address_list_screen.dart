import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/utils/save_status.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/customer_profile/application/address_providers.dart';
import 'package:kaammitra_mobile/features/customer_profile/domain/entities/address.dart';
import 'package:kaammitra_mobile/features/customer_profile/presentation/address_labels.dart';
import 'package:kaammitra_mobile/features/customer_profile/presentation/save_notice.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Up to five places. One of them is the main address for new enquiries.
class AddressListScreen extends ConsumerWidget {
  const AddressListScreen({
    required this.onAdd,
    required this.onEdit,
    required this.onBack,
    super.key,
  });

  final VoidCallback onAdd;
  final ValueChanged<String> onEdit;
  final VoidCallback onBack;

  Future<void> _setMain(BuildContext context, WidgetRef ref, String id) async {
    final UserProfile? profile = ref.read(currentProfileProvider);
    if (profile == null) {
      return;
    }
    try {
      final SaveStatus status = await ref
          .read(addressRepositoryProvider)
          .setMain(profile.uid, id);
      if (context.mounted) {
        showSaveNotice(context, status);
      }
    } on Object catch (error) {
      if (context.mounted) {
        showNotice(
          context,
          failureMessage(AppLocalizations.of(context), error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: BrandAppBar(title: l10n.addressesTitle, onBack: onBack),
      body: ref
          .watch(addressesProvider)
          .when(
            skipLoadingOnReload: true,
            loading: () => const Padding(
              padding: EdgeInsets.all(AppSpacing.screen),
              child: SkeletonGroup(child: Skeleton(height: 120)),
            ),
            error: (Object error, StackTrace stack) => LoadErrorView(
              message: failureMessage(l10n, error),
              actionLabel: l10n.actionRetry,
              onAction: () => ref.invalidate(addressesProvider),
            ),
            data: (List<Address> addresses) => addresses.isEmpty
                ? MessageView(
                    icon: Icons.add_location_alt_outlined,
                    message: l10n.addressesEmpty,
                    actionLabel: l10n.addressAdd,
                    onAction: onAdd,
                  )
                : _list(context, ref, addresses),
          ),
    );
  }

  Widget _list(BuildContext context, WidgetRef ref, List<Address> addresses) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? mainId = ref.watch(mainAddressProvider)?.id;
    return PageScroll(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xs,
        AppSpacing.screen,
        AppSpacing.xl,
      ),
      children: <Widget>[
        for (final Address address in addresses) ...<Widget>[
          _AddressCard(
            address: address,
            isMain: address.id == mainId,
            onEdit: () => onEdit(address.id),
            onSetMain: () => unawaited(_setMain(context, ref, address.id)),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (freeAddressSlot(addresses) == null)
          Text(
            l10n.addressesFull,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: context.palette.inkMuted),
          )
        else
          AppButton(
            label: l10n.addressAdd,
            kind: AppButtonKind.secondary,
            icon: Icons.add,
            onPressed: onAdd,
          ),
      ],
    );
  }
}

class _AddressCard extends ConsumerWidget {
  const _AddressCard({
    required this.address,
    required this.isMain,
    required this.onEdit,
    required this.onSetMain,
  });

  final Address address;
  final bool isMain;
  final VoidCallback onEdit;
  final VoidCallback onSetMain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final String language = Localizations.localeOf(context).languageCode;
    final ServiceArea? area = ref.watch(areaByIdProvider(address.areaId));

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              IconBadge(icon: address.label.icon, size: 46),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: AppSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(address.label.text(l10n), style: text.titleMedium),
                        if (isMain)
                          StatusPill(
                            label: l10n.addressMain,
                            color: context.palette.success,
                            background: context.palette.successSoft,
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(address.line1, style: text.bodyLarge),
                    if (address.landmark.isNotEmpty)
                      Text(address.landmark, style: text.bodyMedium),
                    Text(
                      <String>[
                        // A place can be switched off after it was saved.
                        ?area?.name.resolve(language),
                        address.pincode,
                      ].join(' · '),
                      style: text.bodyMedium?.copyWith(
                        color: context.palette.inkMuted,
                      ),
                    ),
                    if (address.position != null)
                      Text(
                        l10n.addressPositionSaved,
                        style: text.bodyMedium?.copyWith(
                          color: context.palette.inkMuted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          Wrap(
            alignment: WrapAlignment.end,
            children: <Widget>[
              if (!isMain)
                AppButton(
                  label: l10n.addressMakeMain,
                  kind: AppButtonKind.text,
                  isExpanded: false,
                  onPressed: onSetMain,
                ),
              AppButton(
                label: l10n.actionEdit,
                kind: AppButtonKind.text,
                icon: Icons.edit_outlined,
                isExpanded: false,
                onPressed: onEdit,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
