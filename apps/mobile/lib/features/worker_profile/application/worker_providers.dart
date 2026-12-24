import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/prepared_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/work_photo.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_review.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/repositories/worker_repository.dart';

final workerRepositoryProvider = Provider<WorkerRepository>(
  (ref) => throw StateError('workerRepositoryProvider is set in bootstrap.'),
);

final _uidProvider = Provider.autoDispose<String?>(
  (ref) => ref.watch(
    currentProfileProvider.select((UserProfile? profile) => profile?.uid),
  ),
);

/// Loading until somebody is signed in. Null means: not registered yet.
final ownWorkerProvider = StreamProvider.autoDispose<WorkerProfile?>((ref) {
  final String? uid = ref.watch(_uidProvider);
  return uid == null
      ? const Stream<WorkerProfile?>.empty()
      : ref.watch(workerRepositoryProvider).watchProfile(uid);
});

final ownPhotosProvider = StreamProvider.autoDispose<List<WorkPhoto>>((ref) {
  final String? uid = ref.watch(_uidProvider);
  return uid == null
      ? const Stream<List<WorkPhoto>>.empty()
      : ref.watch(workerRepositoryProvider).watchPhotos(uid);
});

final ownReviewProvider = StreamProvider.autoDispose<WorkerReview>((ref) {
  final String? uid = ref.watch(_uidProvider);
  return uid == null
      ? const Stream<WorkerReview>.empty()
      : ref.watch(workerRepositoryProvider).watchReview(uid);
});

/// The places within the radius, nearest first. The backend works with the
/// same rule: distance between the middles of the places.
List<ServiceArea> coveredAreas(
  ServiceArea home,
  int radiusKm,
  List<ServiceArea> areas,
) {
  final GeoPosition middle = home.centroid;
  return areas
      .where(
        (ServiceArea area) => area.centroid.distanceKmTo(middle) <= radiusKm,
      )
      .toList()
    ..sort(
      (ServiceArea a, ServiceArea b) => a.centroid
          .distanceKmTo(middle)
          .compareTo(b.centroid.distanceKmTo(middle)),
    );
}

final workerCoverageProvider = Provider.autoDispose
    .family<List<ServiceArea>, ({String areaId, int radiusKm})>((ref, query) {
      final ServiceArea? home = ref.watch(areaByIdProvider(query.areaId));
      final List<ServiceArea> areas =
          ref.watch(activeAreasProvider).value ?? const <ServiceArea>[];
      return home == null
          ? const <ServiceArea>[]
          : coveredAreas(home, query.radiusKm, areas);
    });

/// Null when the worker does not use WhatsApp.
final ownWhatsappProvider = FutureProvider.autoDispose.family<String?, String>(
  (ref, String uid) =>
      ref.watch(workerRepositoryProvider).getWhatsappPhone(uid),
);

/// Null when staff have not prepared anything for this phone number.
final preparedProfileProvider = FutureProvider.autoDispose<PreparedProfile?>((
  ref,
) async {
  final String? phone = ref.watch(
    authUserProvider.select(
      (AsyncValue<AuthUser?> login) => login.value?.phone,
    ),
  );
  return phone == null || phone.isEmpty
      ? null
      : ref.watch(workerRepositoryProvider).getPrepared(phone);
});
