import 'package:kaammitra_mobile/features/customer_profile/domain/entities/address.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

extension AddressLabelText on AddressLabel {
  String text(AppLocalizations l10n) => switch (this) {
    AddressLabel.home => l10n.addressLabelHome,
    AddressLabel.work => l10n.addressLabelWork,
    AddressLabel.other => l10n.addressLabelOther,
  };

  IconData get icon => switch (this) {
    AddressLabel.home => Icons.home_outlined,
    AddressLabel.work => Icons.storefront_outlined,
    AddressLabel.other => Icons.place_outlined,
  };
}
