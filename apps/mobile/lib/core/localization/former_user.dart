import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';

/// The name is empty after somebody has deleted the account.
String nameOrFormer(AppLocalizations l10n, String name) =>
    name.isEmpty ? l10n.formerUser : name;
