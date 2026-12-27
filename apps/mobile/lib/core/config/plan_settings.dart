/// What a plan allows. Must match packages/contracts/plan_rules.json; a test
/// checks this.
class PlanLimits {
  const PlanLimits({
    required this.services,
    required this.photos,
    required this.radiusKm,
    this.rankBoost = 0,
  });

  /// What everybody has until plans are switched on, and during the trial.
  static const PlanLimits pilot = PlanLimits(
    services: 3,
    photos: 20,
    radiusKm: 20,
  );

  /// Used until the backend sends the limits of the free plan.
  static const PlanLimits free = PlanLimits(
    services: 1,
    photos: 3,
    radiusKm: 5,
  );

  final int services;
  final int photos;
  final int radiusKm;

  /// Points for the place in the results, from 0 to 10.
  final int rankBoost;

  /// Null for anything damaged. The same rule as in the backend.
  static PlanLimits? fromMap(Object? value) {
    int? limit(String field, int max) {
      final Object? number = value is Map<Object?, Object?>
          ? value[field]
          : null;
      return number is int && number >= 0
          ? (number < max ? number : max)
          : null;
    }

    return switch ((
      limit('services', 5),
      limit('portfolio', 40),
      limit('radiusKm', 35),
      limit('rankBoost', 10),
    )) {
      (
        final int services,
        final int photos,
        final int radiusKm,
        final int rankBoost,
      ) =>
        PlanLimits(
          services: services,
          photos: photos,
          radiusKm: radiusKm,
          rankBoost: rankBoost,
        ),
      _ => null,
    };
  }

  /// The better value of each limit.
  PlanLimits orBetter(PlanLimits other) {
    int larger(int a, int b) => a > b ? a : b;
    return PlanLimits(
      services: larger(services, other.services),
      photos: larger(photos, other.photos),
      radiusKm: larger(radiusKm, other.radiusKm),
      rankBoost: larger(rankBoost, other.rankBoost),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PlanLimits &&
      other.services == services &&
      other.photos == photos &&
      other.radiusKm == radiusKm &&
      other.rankBoost == rankBoost;

  @override
  int get hashCode => Object.hash(services, photos, radiusKm, rankBoost);
}

/// The switch between the free pilot and plans. Set by staff.
class PlanSettings {
  const PlanSettings({
    this.isOn = false,
    this.startedAt,
    this.trialUntil,
    this.freeLimits = PlanLimits.free,
  });

  final bool isOn;
  final DateTime? startedAt;

  /// Workers from before [startedAt] keep the limits of the pilot until then.
  final DateTime? trialUntil;
  final PlanLimits freeLimits;
}
