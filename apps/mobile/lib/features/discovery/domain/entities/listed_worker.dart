import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/core/utils/rating_totals.dart';

enum WorkerAvailability { available, busy, off }

/// Opening times of one weekday, in minutes since midnight.
typedef OpenHours = ({int from, int to});

/// A checked worker as customers see them. There is no phone number here; it
/// comes from [DiscoveryRepository.getContact] after signing in.
class ListedWorker {
  const ListedWorker({
    required this.id,
    required this.displayName,
    this.photoPath,
    this.thumbPath,
    this.about = '',
    this.serviceIds = const <String>[],
    this.experienceYears,
    this.languages = const <String>[],
    this.visitChargePaise,
    this.startingPricePaise,
    this.areaName = const LocalizedText(<String, String>{}),
    this.position,
    this.radiusKm,
    this.hours = const <int, OpenHours>{},
    this.availability = WorkerAvailability.available,
    this.availableFrom,
    this.isVerified = false,
    this.rating = const RatingTotals(),
    this.responseRate,
    this.hasWhatsapp = false,
  });

  final String id;
  final String displayName;
  final String? photoPath;
  final String? thumbPath;
  final String about;

  /// The first one is the main service.
  final List<String> serviceIds;
  final int? experienceYears;

  /// Language codes, for example `hi`.
  final List<String> languages;

  /// Null means that the price is agreed on the spot.
  final int? visitChargePaise;
  final int? startingPricePaise;

  /// The locality, never the address.
  final LocalizedText areaName;

  /// The middle of the locality.
  final GeoPosition? position;
  final int? radiusKm;

  /// By weekday, from 1 for Monday to 7 for Sunday. A missing day is closed.
  final Map<int, OpenHours> hours;
  final WorkerAvailability availability;

  /// The first working day after a break.
  final DateTime? availableFrom;
  final bool isVerified;
  final RatingTotals rating;

  /// From 0 to 1. Null until there are enough enquiries.
  final double? responseRate;
  final bool hasWhatsapp;

  /// A break ends by itself on the day that the worker named.
  WorkerAvailability availabilityAt(DateTime now) =>
      availability == WorkerAvailability.off &&
          !(availableFrom?.isAfter(now) ?? true)
      ? WorkerAvailability.available
      : availability;

  double? distanceKmFrom(GeoPosition? place) =>
      place == null ? null : position?.distanceKmTo(place);
}
