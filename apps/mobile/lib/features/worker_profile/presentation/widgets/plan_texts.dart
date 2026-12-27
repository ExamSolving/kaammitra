import 'package:kaammitra_mobile/features/worker_plan/domain/entities/plan_rights.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

String planName(BuildContext context, PlanRights rights) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final String name =
      rights.name?.resolve(Localizations.localeOf(context).languageCode) ?? '';
  return switch (rights.state) {
    PlanState.pilot || PlanState.trial => l10n.planTrial,
    PlanState.free => l10n.planFree,
    PlanState.active || PlanState.grace => name.isEmpty ? l10n.planTitle : name,
  };
}

String planUntil(BuildContext context, PlanRights rights) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final DateTime? until = rights.until;
  if (until == null) {
    return l10n.planNoEnd;
  }
  final String day = MaterialLocalizations.of(
    context,
  ).formatMediumDate(until.toLocal());
  return rights.state == PlanState.grace
      ? l10n.planGraceUntil(day)
      : l10n.planUntil(day);
}
