import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/services/location_service.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/live_location.dart';
import 'package:kaammitra_mobile/features/jobs/domain/repositories/job_repository.dart';

/// Before the work is done, somebody may still have to find the way.
bool needsWay(BookingStatus status) =>
    status == BookingStatus.confirmed || status == BookingStatus.inProgress;

/// Sends the customer's position to one worker while the app is open. It goes
/// on when the customer looks at other pages, and ends after two hours, with
/// the work, at sign-out or when the customer stops it. The app never asks for
/// the position in the background.
class LocationShare extends Notifier<String?> {
  /// Somebody in a car would otherwise write every two seconds.
  static const Duration _pause = Duration(seconds: 15);

  StreamSubscription<GeoPosition>? _positions;
  Timer? _next;
  GeoPosition? _latest;
  ProviderSubscription<AsyncValue<Booking?>>? _booking;
  Timer? _end;

  /// The ID of the job, or null.
  @override
  String? build() {
    ref
      ..listen<String?>(
        currentProfileProvider.select((UserProfile? profile) => profile?.uid),
        (String? before, String? after) => _forget(),
      )
      ..onDispose(_close);
    return null;
  }

  /// Throws an `AppFailure` when the position is not allowed or not found.
  Future<void> start(Enquiry enquiry, {DateTime? until}) async {
    final LocationService location = ref.read(locationServiceProvider);
    final JobRepository jobs = ref.read(jobRepositoryProvider);
    final String? earlier = state;
    if (earlier != null && earlier != enquiry.id) {
      await stop();
    }
    final DateTime end = until ?? DateTime.now().add(LiveLocation.longest);
    await jobs.shareLocation(
      enquiry,
      await location.currentPosition(isExact: true),
      until: end,
    );
    _close();
    state = enquiry.id;
    _end = Timer(end.difference(DateTime.now()), () => unawaited(stop()));
    _positions = location.watchPosition().listen(
      (GeoPosition position) {
        void send(GeoPosition position) => unawaited(
          jobs
              .shareLocation(enquiry, position, until: end)
              .catchError((Object _) {}),
        );
        if (_next?.isActive ?? false) {
          // The last one of the pause follows, so nobody ends in the wrong place.
          _latest = position;
          return;
        }
        send(position);
        _next = Timer.periodic(_pause, (Timer timer) {
          final GeoPosition? latest = _latest;
          _latest = null;
          if (latest == null) {
            timer.cancel();
          } else {
            send(latest);
          }
        });
      },
      // Location was switched off. The last position stays for the worker.
      onError: (Object _) {},
    );
    _booking = ref.listen(bookingProvider(enquiry.id), (
      AsyncValue<Booking?>? before,
      AsyncValue<Booking?> after,
    ) {
      final Booking? booking = after.value;
      if (booking != null && !needsWay(booking.status)) {
        unawaited(stop());
      }
    });
  }

  /// Also removes what an earlier start of the app has shared.
  Future<void> stop([String? id]) async {
    final String? shared = id ?? state;
    _forget();
    if (shared != null) {
      try {
        await ref.read(jobRepositoryProvider).stopSharing(shared);
      } on Object {
        // It ends by itself after two hours.
      }
    }
  }

  void _forget() {
    _close();
    state = null;
  }

  void _close() {
    unawaited(_positions?.cancel());
    _booking?.close();
    _end?.cancel();
    _next?.cancel();
    _positions = null;
    _booking = null;
    _end = null;
    _next = null;
    _latest = null;
  }
}

final locationShareProvider = NotifierProvider<LocationShare, String?>(
  LocationShare.new,
);
