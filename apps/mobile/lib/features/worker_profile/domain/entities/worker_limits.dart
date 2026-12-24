/// The limits of the free pilot. The backend checks them again. A test
/// compares them with packages/contracts/worker_limits.json.
abstract final class WorkerLimits {
  static const int services = 3;
  static const int radiusKm = 20;
  static const int photos = 20;
}
