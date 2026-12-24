import 'package:kaammitra_mobile/core/utils/save_status.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/worker_details.dart';

/// Every method throws an `AppFailure` on error.
abstract interface class SavedWorkerRepository {
  /// The newest first.
  Stream<List<SavedWorker>> watch(String uid);

  Future<SaveStatus> add(String uid, ListedWorker worker);

  Future<SaveStatus> remove(String uid, String workerId);
}
