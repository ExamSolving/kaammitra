/// What became of the worker's request to look at a suspension again.
enum Appeal { open, refused }

/// What staff told the worker, and what still waits for them.
class WorkerReview {
  const WorkerReview({
    this.reasonCode,
    this.message,
    this.hasPendingChanges = false,
    this.suspendedUntil,
    this.appeal,
    this.appealAgainFrom,
  });

  /// One of packages/contracts/worker_reasons.json. The app translates it.
  final String? reasonCode;

  /// Written by staff, in the worker's language.
  final String? message;

  /// The approved version stays public until staff have seen the change.
  final bool hasPendingChanges;

  /// Null while there is no suspension, and when staff decide about its end.
  final DateTime? suspendedUntil;
  final Appeal? appeal;

  /// After a refusal the worker has to wait before asking again.
  final DateTime? appealAgainFrom;

  bool canAppeal(DateTime now) => switch (appeal) {
    null => true,
    Appeal.open => false,
    Appeal.refused => !(appealAgainFrom?.isAfter(now) ?? true),
  };

  /// The last day has passed. The worker may return without asking.
  bool hasServed(DateTime now) => !(suspendedUntil?.isAfter(now) ?? true);
}
