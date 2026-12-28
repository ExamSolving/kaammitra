import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/customer_profile/application/address_providers.dart';
import 'package:kaammitra_mobile/features/customer_profile/domain/entities/address.dart';
import 'package:kaammitra_mobile/features/customer_profile/presentation/address_form.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Loads what the form needs, so that the form itself always has its values.
class AddressFormScreen extends ConsumerWidget {
  const AddressFormScreen({
    required this.addressId,
    required this.onChooseArea,
    required this.onDone,
    super.key,
  });

  /// Null for a new address.
  final String? addressId;

  /// Opens the area list. Gives null when nothing was chosen.
  final Future<ServiceArea?> Function(String? selectedId) onChooseArea;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: BrandAppBar(
        title: addressId == null ? l10n.addressAdd : l10n.addressEdit,
        onBack: onDone,
      ),
      body: ref
          .watch(addressesProvider)
          .when(
            skipLoadingOnReload: true,
            loading: () => const Padding(
              padding: EdgeInsets.all(AppSpacing.screen),
              child: SkeletonGroup(child: Skeleton(height: 200)),
            ),
            error: (Object error, StackTrace stack) => LoadErrorView(
              message: failureMessage(l10n, error),
              actionLabel: l10n.actionRetry,
              onAction: () => ref.invalidate(addressesProvider),
            ),
            data: (List<Address> addresses) => _form(l10n, addresses),
          ),
    );
  }

  Widget _form(AppLocalizations l10n, List<Address> addresses) {
    Address? existing;
    for (final Address address in addresses) {
      if (address.id == addressId) {
        existing = address;
      }
    }
    // Deleted on another phone, or an old link.
    if (addressId != null && existing == null) {
      return MessageView(
        icon: Icons.wrong_location_outlined,
        message: l10n.addressMissing,
        actionLabel: l10n.actionBack,
        onAction: onDone,
      );
    }
    return AddressForm(
      // Keeps what was typed when the list changes in the background.
      key: ValueKey<String?>(addressId),
      existing: existing,
      addresses: addresses,
      onChooseArea: onChooseArea,
      onDone: onDone,
    );
  }
}
