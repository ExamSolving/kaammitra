/// The codes are the same as in packages/contracts/support_rules.json. A test
/// compares them.
enum SupportCategory {
  account('account'),
  workerProfile('worker_profile'),
  job('job'),
  app('app'),
  privacy('privacy'),
  other('other');

  const SupportCategory(this.code);

  final String code;
}

abstract final class SupportRules {
  static const int minText = 10;
  static const int maxText = 1000;
  static const int maxOpen = 3;
  static const int daysToAnswer = 2;
}

enum SupportStatus {
  /// The team should answer.
  open('open'),
  waitingUser('waiting_user'),
  resolved('resolved');

  const SupportStatus(this.code);

  final String code;
}

/// A question to the team.
class SupportTicket {
  const SupportTicket({
    required this.id,
    required this.number,
    required this.category,
    required this.firstText,
    required this.status,
    required this.createdAt,
  });

  final String id;

  /// Short, for a phone call.
  final String number;
  final SupportCategory category;
  final String firstText;
  final SupportStatus status;
  final DateTime createdAt;

  bool get isClosed => status == SupportStatus.resolved;
}

class SupportMessage {
  const SupportMessage({
    required this.text,
    required this.isFromTeam,
    required this.at,
  });

  final String text;
  final bool isFromTeam;
  final DateTime at;
}
