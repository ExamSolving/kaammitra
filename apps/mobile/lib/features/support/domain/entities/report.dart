/// The codes are the same as in packages/contracts/report_rules.json. A test
/// compares them.
enum ReportReason {
  safety('safety'),
  fraud('fraud'),
  fakeProfile('fake_profile'),
  abuse('abuse'),
  noShow('no_show'),
  privateDetails('private_details'),
  fakeReview('fake_review'),
  other('other');

  const ReportReason(this.code);

  final String code;
}

/// What a report is about. A job has the ID of its enquiry.
enum ReportTarget {
  user(<ReportReason>[
    ReportReason.safety,
    ReportReason.fraud,
    ReportReason.fakeProfile,
    ReportReason.abuse,
    ReportReason.other,
  ]),
  job(<ReportReason>[
    ReportReason.safety,
    ReportReason.fraud,
    ReportReason.abuse,
    ReportReason.noShow,
    ReportReason.other,
  ]),
  review(<ReportReason>[
    ReportReason.abuse,
    ReportReason.privateDetails,
    ReportReason.fakeReview,
    ReportReason.other,
  ]);

  const ReportTarget(this.reasons);

  final List<ReportReason> reasons;
}

class ReportDraft {
  const ReportDraft({
    required this.target,
    required this.targetId,
    required this.reason,
    required this.details,
    this.photoIds = const <String>[],
    this.alsoBlock = false,
  });

  static const int maxDetails = 1000;

  /// "Something else" needs an explanation.
  static const int minDetailsForOther = 10;

  final ReportTarget target;
  final String targetId;
  final ReportReason reason;
  final String details;
  final List<String> photoIds;
  final bool alsoBlock;
}

/// Somebody whom this person blocked.
class BlockedPerson {
  const BlockedPerson({required this.uid, required this.name});

  final String uid;
  final String name;
}
