import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/worker_details.dart';
import 'package:kaammitra_mobile/features/discovery/domain/repositories/discovery_repository.dart';
import 'package:kaammitra_mobile/features/discovery/domain/repositories/saved_worker_repository.dart';

final discoveryRepositoryProvider = Provider<DiscoveryRepository>(
  (ref) => throw StateError('discoveryRepositoryProvider is set in bootstrap.'),
);

final savedWorkerRepositoryProvider = Provider<SavedWorkerRepository>(
  (ref) =>
      throw StateError('savedWorkerRepositoryProvider is set in bootstrap.'),
);

/// A few workers for the home page. Every worker costs one database read.
const int _nearbyCount = 5;

final nearbyWorkersProvider = FutureProvider.autoDispose
    .family<List<ListedWorker>, String>((ref, String areaId) async {
      final WorkerPage page = await ref
          .watch(discoveryRepositoryProvider)
          .search(areaId: areaId, pageSize: _nearbyCount);
      return page.workers;
    });

/// Null when the worker is not listed any more.
final workerProvider = FutureProvider.autoDispose.family<ListedWorker?, String>(
  (ref, String workerId) =>
      ref.watch(discoveryRepositoryProvider).getWorker(workerId),
);

final workerPhotosProvider = FutureProvider.autoDispose
    .family<List<WorkerPhoto>, String>(
      (ref, String workerId) =>
          ref.watch(discoveryRepositoryProvider).getPhotos(workerId),
    );

/// Stays in the loading state until somebody is signed in.
final savedWorkersProvider = StreamProvider.autoDispose<List<SavedWorker>>((
  ref,
) {
  final String? uid = ref.watch(
    currentProfileProvider.select((UserProfile? profile) => profile?.uid),
  );
  return uid == null
      ? const Stream<List<SavedWorker>>.empty()
      : ref.watch(savedWorkerRepositoryProvider).watch(uid);
});
