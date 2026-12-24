import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/worker_details.dart';

class WorkerPage {
  const WorkerPage({required this.workers, this.next});

  final List<ListedWorker> workers;

  /// Where the next page starts. Null on the last page.
  final Object? next;
}

/// Every method throws an `AppFailure` on error. Everything except
/// [getContact] also works for guests.
abstract interface class DiscoveryRepository {
  /// Workers who come to this place, best ranking first. Without a
  /// [serviceId], for any service.
  Future<WorkerPage> search({
    required String areaId,
    String? serviceId,
    Object? after,
    int pageSize,
  });

  /// Null when the worker does not exist or is not listed.
  Future<ListedWorker?> getWorker(String workerId);

  Future<List<WorkerPhoto>> getPhotos(String workerId);

  /// Needs a login. Every contact is recorded and limited by the backend.
  Future<WorkerContact> getContact(String workerId, ContactChannel channel);
}
