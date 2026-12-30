import 'package:kaammitra_mobile/core/config/plan_settings.dart';
import 'package:kaammitra_mobile/core/utils/rating_totals.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/working_hours.dart';

/// How far the check by staff has come. Only the backend changes it.
enum Verification { draft, submitted, changesRequested, approved, rejected }

enum Availability { available, busy, off }

/// Languages a worker speaks with customers. The names are the stored codes.
enum SpokenLanguage { hi, bho, en, ur }

/// What customers will see, plus the state of the check. The phone number is
/// not here on purpose.
class WorkerProfile {
  const WorkerProfile({
    required this.uid,
    required this.displayName,
    this.photoPath,
    this.about = '',
    this.serviceIds = const <String>[],
    this.experienceYears,
    this.languages = const <SpokenLanguage>[],
    this.visitChargePaise,
    this.startingPricePaise,
    this.homeAreaId,
    this.radiusKm,
    this.workingHours = const WorkingHours(),
    this.availability = Availability.available,
    this.availableFrom,
    this.verification = Verification.draft,
    this.rating = const RatingTotals(),
    this.isPaused = false,
    this.isBlocked = false,
    this.createdAt,
    this.chosenTier = PlanOffer.freeTier,
  });

  final String uid;
  final String displayName;
  final String? photoPath;
  final String about;

  /// The first one is the main service.
  final List<String> serviceIds;
  final int? experienceYears;
  final List<SpokenLanguage> languages;

  /// Null means that the worker names the price after a look.
  final int? visitChargePaise;
  final int? startingPricePaise;
  final String? homeAreaId;
  final int? radiusKm;
  final WorkingHours workingHours;
  final Availability availability;

  /// The first working day after a break, if the worker chose one.
  final DateTime? availableFrom;
  final Verification verification;

  final RatingTotals rating;

  /// The worker is hidden from search by choice.
  final bool isPaused;

  /// Suspended or banned by staff.
  final bool isBlocked;

  /// Workers from the pilot keep its limits for some time.
  final DateTime? createdAt;

  /// The plan that the worker wants. It counts for customers once it is paid.
  final String chosenTier;

  /// Before the first approval, or after staff asked for changes.
  bool get canSubmit =>
      verification == Verification.draft ||
      verification == Verification.changesRequested ||
      verification == Verification.rejected;
}

/// The parts of a profile. Each has one form, used for registration and for
/// later changes.
enum WorkerSection { basics, plan, services, work, area, photos, hours }

/// The steps of the registration, before the last look. The plan comes after
/// the first one when there are plans, see `registrationStepsProvider`.
const List<WorkerSection> registrationSteps = <WorkerSection>[
  WorkerSection.basics,
  WorkerSection.services,
  WorkerSection.work,
  WorkerSection.area,
  WorkerSection.photos,
];

/// True when staff could check this part. Working hours have a useful default,
/// and prices and work photos are optional.
bool isSectionComplete(WorkerProfile? profile, WorkerSection section) {
  if (profile == null) {
    return false;
  }
  return switch (section) {
    WorkerSection.basics => profile.displayName.isNotEmpty,
    WorkerSection.services => profile.serviceIds.isNotEmpty,
    WorkerSection.work => profile.experienceYears != null,
    WorkerSection.area => profile.homeAreaId != null,
    WorkerSection.photos => profile.photoPath != null,
    // Free is the default.
    WorkerSection.plan || WorkerSection.hours => true,
  };
}

/// Where to continue. Null when every step is complete.
WorkerSection? nextRegistrationStep(WorkerProfile? profile) {
  for (final WorkerSection step in registrationSteps) {
    if (!isSectionComplete(profile, step)) {
      return step;
    }
  }
  return null;
}
