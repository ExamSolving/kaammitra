import 'package:kaammitra_mobile/features/worker_profile/data/models/worker_profile_model.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/working_hours.dart';

/// Requests to the backend. Tests compare them with the samples in
/// packages/contracts/samples, which the backend accepts.
abstract final class WorkerPayloads {
  static Map<String, Object?> basics({
    required String displayName,
    required List<SpokenLanguage> languages,
    required String? whatsappPhone,
  }) => <String, Object?>{
    'section': 'basics',
    'displayName': displayName,
    'languages': <String>[
      for (final SpokenLanguage language in languages) language.name,
    ],
    'whatsappPhone': whatsappPhone,
  };

  static Map<String, Object?> plan(String tier) => <String, Object?>{
    'section': 'plan',
    'tier': tier,
  };

  static Map<String, Object?> services(List<String> serviceIds) =>
      <String, Object?>{'section': 'services', 'serviceIds': serviceIds};

  static Map<String, Object?> work({
    required int experienceYears,
    required int? visitChargePaise,
    required int? startingPricePaise,
    required String about,
  }) => <String, Object?>{
    'section': 'work',
    'experienceYears': experienceYears,
    'visitChargePaise': visitChargePaise,
    'startingPricePaise': startingPricePaise,
    'about': about,
  };

  static Map<String, Object?> area({
    required String areaId,
    required int radiusKm,
  }) => <String, Object?>{
    'section': 'area',
    'homeAreaId': areaId,
    'radiusKm': radiusKm,
  };

  static Map<String, Object?> hours(WorkingHours hours) => <String, Object?>{
    'section': 'hours',
    'workingHours': WorkerProfileModel.hoursToMap(hours),
  };

  static Map<String, Object?> availability(
    Availability value, {
    DateTime? availableFrom,
  }) => <String, Object?>{
    'action': value.name,
    if (value == Availability.off)
      'availableFrom': availableFrom == null ? null : _day(availableFrom),
  };

  static Map<String, Object?> submit({required String languageCode}) =>
      <String, Object?>{'agrees': true, 'language': languageCode};

  static Map<String, Object?> appeal(String note) => <String, Object?>{
    'note': note,
  };

  static String _day(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
