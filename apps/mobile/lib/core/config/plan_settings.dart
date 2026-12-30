import 'package:kaammitra_mobile/core/localization/localized_text.dart';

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
    photos: 1,
    radiusKm: 3,
  );

  /// These values and more mean that there is no limit.
  static const int anyServices = 30;
  static const int anyDistanceKm = 500;

  bool get hasAnyServices => services >= anyServices;
  bool get hasAnyDistance => radiusKm >= anyDistanceKm;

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
      limit('services', anyServices),
      limit('portfolio', 40),
      limit('radiusKm', anyDistanceKm),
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

/// A plan that is on sale. Staff change it in the portal.
class PlanOffer {
  const PlanOffer({
    required this.id,
    required this.tier,
    required this.name,
    required this.durationDays,
    required this.pricePaise,
    required this.limits,
  });

  static const String freeTier = 'free';

  final String id;
  final String tier;
  final LocalizedText name;

  /// 0 for the free plan, which never ends.
  final int durationDays;
  final int pricePaise;
  final PlanLimits limits;

  bool get isFree => tier == freeTier;

  /// Leaves out anything damaged.
  static List<PlanOffer> listFrom(Object? value) => <PlanOffer>[
    if (value is List<Object?>)
      for (final Object? item in value)
        if (item case {
          'id': final String id,
          'tier': final String tier,
          'name': final Map<Object?, Object?> name,
          'durationDays': final int durationDays,
          'pricePaise': final int pricePaise,
          'limits': final Object? limits,
        })
          if (PlanLimits.fromMap(limits) case final PlanLimits limits)
            PlanOffer(
              id: id,
              tier: tier,
              name: LocalizedText.fromMap(name),
              durationDays: durationDays,
              pricePaise: pricePaise,
              limits: limits,
            ),
  ];
}

/// The switch between the free pilot and plans. Set by staff.
class PlanSettings {
  const PlanSettings({
    this.isOn = false,
    this.startedAt,
    this.trialUntil,
    this.freeLimits = PlanLimits.free,
    this.offers = const <PlanOffer>[],
  });

  final bool isOn;
  final DateTime? startedAt;

  /// Workers from before [startedAt] keep the limits of the pilot until then.
  final DateTime? trialUntil;
  final PlanLimits freeLimits;

  /// Free first, then from the smallest to the largest.
  final List<PlanOffer> offers;

  /// Whether a worker has anything to choose from.
  bool get hasChoice => isOn && offers.length > 1;
}
