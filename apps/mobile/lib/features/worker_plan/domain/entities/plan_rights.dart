import 'package:kaammitra_mobile/core/config/plan_settings.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/entities/entitlement.dart';

enum PlanState { pilot, trial, free, active, grace }

/// What a worker may use at one moment. The backend decides; this only shows
/// the same. Both are tested with packages/contracts/plan_rights.json.
class PlanRights {
  const PlanRights({
    required this.state,
    required this.limits,
    this.until,
    this.name,
    this.tier,
  });

  factory PlanRights.at(
    DateTime now, {
    required PlanSettings settings,
    required DateTime? workerCreatedAt,
    required Entitlement? entitlement,
  }) {
    if (!settings.isOn) {
      return pilot;
    }
    final DateTime? trialUntil = settings.trialUntil;
    final DateTime? startedAt = settings.startedAt;
    final bool isInTrial =
        trialUntil != null &&
        startedAt != null &&
        workerCreatedAt != null &&
        now.isBefore(trialUntil) &&
        workerCreatedAt.isBefore(startedAt);
    final PlanLimits base = isInTrial
        ? settings.freeLimits.orBetter(PlanLimits.pilot)
        : settings.freeLimits;

    if (entitlement != null && now.isBefore(entitlement.graceUntil)) {
      final bool isActive = now.isBefore(entitlement.validUntil);
      return PlanRights(
        state: isActive ? PlanState.active : PlanState.grace,
        limits: base.orBetter(entitlement.limits),
        until: isActive ? entitlement.validUntil : entitlement.graceUntil,
        name: entitlement.name,
        tier: entitlement.tier,
      );
    }
    return isInTrial
        ? PlanRights(state: PlanState.trial, limits: base, until: trialUntil)
        : PlanRights(state: PlanState.free, limits: base);
  }

  /// Plans are switched off. The app does not mention them.
  static const PlanRights pilot = PlanRights(
    state: PlanState.pilot,
    limits: PlanLimits.pilot,
  );

  final PlanState state;
  final PlanLimits limits;

  /// When this state ends by itself.
  final DateTime? until;

  /// Only while the worker has a plan.
  final LocalizedText? name;
  final String? tier;
}
