import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/core/utils/rating_totals.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/worker_details.dart';

/// Reads the public records of workers. A damaged value is left out, so one
/// mistake never empties a whole list.
abstract final class ListedWorkerModel {
  static const List<String> _days = <String>[
    'mon',
    'tue',
    'wed',
    'thu',
    'fri',
    'sat',
    'sun',
  ];

  static ListedWorker fromMap(String id, Map<String, Object?> data) {
    final Object? areaName = data['homeAreaName'];
    final Object? centroid = data['centroid'];
    final Object? availableFrom = data['availableFrom'];
    final Object? badges = data['badges'];
    return ListedWorker(
      id: id,
      displayName: _text(data['displayName']) ?? '',
      photoPath: _text(data['photoPath']),
      thumbPath: _text(data['thumbPath']),
      about: _text(data['about']) ?? '',
      // What the worker's plan shows. Older records have only the rest.
      serviceIds: _texts(data['shownServiceIds'] ?? data['serviceIds']),
      experienceYears: _number(data['experienceYears'])?.toInt(),
      languages: _texts(data['languages']),
      visitChargePaise: _number(data['visitChargePaise'])?.toInt(),
      startingPricePaise: _number(data['startingPricePaise'])?.toInt(),
      areaName: areaName is Map<Object?, Object?>
          ? LocalizedText.fromMap(areaName)
          : const LocalizedText(<String, String>{}),
      position: centroid is GeoPoint
          ? GeoPosition(centroid.latitude, centroid.longitude)
          : null,
      radiusKm: _number(data['reachKm'] ?? data['radiusKm'])?.toInt(),
      hours: _hours(data['workingHours']),
      availability:
          WorkerAvailability.values.asNameMap()[data['availability']] ??
          WorkerAvailability.available,
      availableFrom: availableFrom is Timestamp ? availableFrom.toDate() : null,
      isVerified: badges is List<Object?> && badges.contains('verified'),
      rating: RatingTotals.fromMap(data),
      responseRate: _number(data['responseRate'])?.toDouble(),
      hasWhatsapp: data['hasWhatsapp'] == true,
    );
  }

  static WorkerPhoto photoFromMap(String id, Map<String, Object?> data) =>
      WorkerPhoto(
        id: id,
        path: _text(data['path']) ?? '',
        thumbPath: _text(data['thumbPath']) ?? '',
        serviceId: _text(data['serviceId']) ?? '',
      );

  /// See packages/contracts/samples/get_worker_contact_response.json.
  static WorkerContact? contactFromMap(Map<String, Object?> data) {
    final String? phone = _text(data['phone']);
    return phone == null
        ? null
        : WorkerContact(
            phone: phone,
            whatsappPhone: _text(data['whatsappPhone']),
          );
  }

  static Map<int, OpenHours> _hours(Object? value) => <int, OpenHours>{
    if (value is Map<Object?, Object?>)
      for (final (int index, String day) in _days.indexed)
        if (value[day] case <Object?>[final String start, final String end])
          if ((_minutes(start), _minutes(end)) case (
            final int from,
            final int to,
          ))
            index + 1: (from: from, to: to),
  };

  static int? _minutes(String clock) {
    final List<int?> parts = clock.split(':').map(int.tryParse).toList();
    return switch (parts) {
      <int?>[final int hour, final int minute] => hour * 60 + minute,
      _ => null,
    };
  }

  static String? _text(Object? value) => value is String ? value : null;

  static num? _number(Object? value) => value is num ? value : null;

  static List<String> _texts(Object? value) => value is List<Object?>
      ? value.whereType<String>().toList(growable: false)
      : const <String>[];
}
