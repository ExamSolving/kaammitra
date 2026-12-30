import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/discovery/application/discovery_providers.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/domain/repositories/discovery_repository.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/job_contact.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/live_location.dart';
import 'package:kaammitra_mobile/features/jobs/domain/repositories/job_repository.dart';

final jobRepositoryProvider = Provider<JobRepository>(
  (ref) => throw StateError('jobRepositoryProvider is set in bootstrap.'),
);

final _uidProvider = Provider.autoDispose<String?>(
  (ref) => ref.watch(
    currentProfileProvider.select((UserProfile? profile) => profile?.uid),
  ),
);

/// Empty while nobody is signed in, so that nobody sees the work of the
/// person before.
final sentEnquiriesProvider = StreamProvider.autoDispose<List<Enquiry>>((ref) {
  final String? uid = ref.watch(_uidProvider);
  return uid == null
      ? Stream<List<Enquiry>>.value(const <Enquiry>[])
      : ref.watch(jobRepositoryProvider).watchSent(uid);
});

final receivedEnquiriesProvider = StreamProvider.autoDispose<List<Enquiry>>((
  ref,
) {
  final String? uid = ref.watch(_uidProvider);
  return uid == null
      ? Stream<List<Enquiry>>.value(const <Enquiry>[])
      : ref.watch(jobRepositoryProvider).watchReceived(uid);
});

final enquiryProvider = StreamProvider.autoDispose.family<Enquiry?, String>((
  ref,
  String id,
) {
  // Another person may not see it, so ask again after a change of login.
  final String? uid = ref.watch(_uidProvider);
  return uid == null
      ? const Stream<Enquiry?>.empty()
      : ref.watch(jobRepositoryProvider).watchEnquiry(id);
});

/// Null when there is no accepted work.
final bookingProvider = StreamProvider.autoDispose.family<Booking?, String>((
  ref,
  String id,
) {
  final String? uid = ref.watch(_uidProvider);
  return uid == null
      ? const Stream<Booking?>.empty()
      : ref.watch(jobRepositoryProvider).watchBooking(id);
});

final jobContactProvider = FutureProvider.autoDispose
    .family<JobContact?, String>(
      (ref, String id) => ref.watch(jobRepositoryProvider).getContact(id),
    );

/// Only pages of agreed work ask for it, so it is read only while it is seen.
final liveLocationProvider = StreamProvider.autoDispose
    .family<LiveLocation?, String>(
      (ref, String id) =>
          ref.watch(jobRepositoryProvider).watchLiveLocation(id),
    );

const int _alternatives = 3;

/// Other workers for the same work and place.
final otherWorkersProvider = FutureProvider.autoDispose
    .family<
      List<ListedWorker>,
      ({String workerId, String serviceId, String areaId})
    >((ref, query) async {
      final WorkerPage page = await ref
          .watch(discoveryRepositoryProvider)
          .search(
            areaId: query.areaId,
            serviceId: query.serviceId,
            pageSize: _alternatives + 1,
          );
      return page.workers
          .where((ListedWorker worker) => worker.id != query.workerId)
          .take(_alternatives)
          .toList();
    });
