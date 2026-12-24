import 'package:flutter/widgets.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/utils/save_status.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';

/// Honest about a change that has not reached the server yet.
void showSaveNotice(BuildContext context, SaveStatus status) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  showNotice(context, switch (status) {
    SaveStatus.saved => l10n.saveDone,
    SaveStatus.waiting => l10n.saveWaiting,
  });
}
