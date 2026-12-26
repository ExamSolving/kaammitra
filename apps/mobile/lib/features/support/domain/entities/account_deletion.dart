/// A deletion that waits for its day and can still be cancelled.
class AccountDeletion {
  const AccountDeletion({
    required this.scheduledFor,
    this.waitsForJobs = false,
  });

  /// The same as in functions/src/accounts/account_deletion.ts.
  static const int waitDays = 7;

  final DateTime scheduledFor;

  /// Open work must be finished or cancelled first.
  final bool waitsForJobs;
}
