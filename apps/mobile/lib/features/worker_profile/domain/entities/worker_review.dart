/// What staff told the worker, and what still waits for them.
class WorkerReview {
  const WorkerReview({this.message, this.hasPendingChanges = false});

  final String? message;

  /// The approved version stays public until staff have seen the change.
  final bool hasPendingChanges;
}
