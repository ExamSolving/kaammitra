import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/config/plan_settings.dart';
import 'package:kaammitra_mobile/core/utils/rating_totals.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/prepared_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/work_photo.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_review.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/working_hours.dart';

/// Reads the documents in `workers/{uid}`. A damaged value is left out, so one
/// mistake never hides the whole profile.
abstract final class WorkerProfileModel {
  static const Map<String, Verification> _verification = <String, Verification>{
    'draft': Verification.draft,
    'submitted': Verification.submitted,
    'changes_requested': Verification.changesRequested,
    'approved': Verification.approved,
    'rejected': Verification.rejected,
  };

  static WorkerProfile fromMap(String uid, Map<String, Object?> data) {
    final Object? availableFrom = data['availableFrom'];
    final Object? accountStatus = data['accountStatus'];
    final Object? createdAt = data['createdAt'];
    return WorkerProfile(
      uid: uid,
      displayName: _text(data['displayName']) ?? '',
      photoPath: _text(data['photoPath']),
      about: _text(data['about']) ?? '',
      serviceIds: _texts(data['serviceIds']),
      experienceYears: _whole(data['experienceYears']),
      languages: <SpokenLanguage>[
        for (final String code in _texts(data['languages']))
          ?SpokenLanguage.values.asNameMap()[code],
      ],
      visitChargePaise: _whole(data['visitChargePaise']),
      startingPricePaise: _whole(data['startingPricePaise']),
      homeAreaId: _text(data['homeAreaId']),
      radiusKm: _whole(data['radiusKm']),
      workingHours: _hours(data['workingHours']),
      availability:
          Availability.values.asNameMap()[data['availability']] ??
          Availability.available,
      availableFrom: availableFrom is Timestamp ? availableFrom.toDate() : null,
      verification:
          _verification[data['verificationStatus']] ?? Verification.draft,
      rating: RatingTotals.fromMap(data),
      isPaused: accountStatus == 'paused',
      isBlocked: accountStatus == 'suspended' || accountStatus == 'banned',
      chosenTier: _text(data['chosenTier']) ?? PlanOffer.freeTier,
      createdAt: createdAt is Timestamp ? createdAt.toDate() : null,
    );
  }

  static WorkPhoto photoFromMap(String id, Map<String, Object?> data) =>
      WorkPhoto(
        id: id,
        path: _text(data['path']) ?? '',
        thumbPath: _text(data['thumbPath']) ?? '',
        serviceId: _text(data['serviceId']) ?? '',
        isHidden: data['status'] == 'hidden',
      );

  /// The same as in functions/src/workers/request_reinstatement.ts.
  static const Duration _appealPause = Duration(days: 30);

  /// Null when it has expired; deleting it can take a day longer.
  static PreparedProfile? preparedFromMap(
    Map<String, Object?> data, {
    required DateTime now,
  }) {
    final Object? expireAt = data['expireAt'];
    return expireAt is Timestamp && expireAt.toDate().isAfter(now)
        ? PreparedProfile(
            displayName: _text(data['displayName']) ?? '',
            serviceIds: _texts(data['serviceIds']),
          )
        : null;
  }

  static WorkerReview reviewFromMap(Map<String, Object?>? data) {
    final Object? pending = data?['pendingChanges'];
    final Object? suspendedUntil = data?['suspendedUntil'];
    final Object? appealDecidedAt = data?['appealDecidedAt'];
    return WorkerReview(
      reasonCode: _text(data?['statusReasonCode']),
      suspendedUntil: suspendedUntil is Timestamp
          ? suspendedUntil.toDate()
          : null,
      appeal: Appeal.values.asNameMap()[data?['appealStatus']],
      appealAgainFrom: appealDecidedAt is Timestamp
          ? appealDecidedAt.toDate().add(_appealPause)
          : null,
      message: _text(data?['messageToWorker']),
      hasPendingChanges: pending is Map<Object?, Object?> && pending.isNotEmpty,
    );
  }

  /// See packages/contracts/samples/save_worker_hours_request.json.
  static Map<String, Object?> hoursToMap(WorkingHours hours) =>
      <String, Object?>{
        for (final Weekday day in Weekday.values)
          if (hours.days.contains(day))
            day.name: <String>[_clock(hours.from), _clock(hours.to)],
      };

  static WorkingHours _hours(Object? value) {
    if (value is! Map<Object?, Object?>) {
      return const WorkingHours();
    }
    final Set<Weekday> days = <Weekday>{};
    int? from;
    int? to;
    for (final Weekday day in Weekday.values) {
      if (value[day.name] case <Object?>[
        final String start,
        final String end,
      ]) {
        days.add(day);
        from ??= _minutes(start);
        to ??= _minutes(end);
      }
    }
    return from == null || to == null
        ? const WorkingHours()
        : WorkingHours(days: days, from: from, to: to);
  }

  static String _clock(DayMinutes minutes) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(minutes ~/ 60)}:${two(minutes % 60)}';
  }

  static DayMinutes? _minutes(String clock) {
    final List<int?> parts = clock.split(':').map(int.tryParse).toList();
    return switch (parts) {
      <int?>[final int hour, final int minute] => hour * 60 + minute,
      _ => null,
    };
  }

  static String? _text(Object? value) => value is String ? value : null;

  static int? _whole(Object? value) => value is num ? value.toInt() : null;

  static List<String> _texts(Object? value) => value is List<Object?>
      ? value.whereType<String>().toList(growable: false)
      : const <String>[];
}
