/// The same as in packages/contracts/review_rules.json. A test compares them.
abstract final class ReviewRules {
  static const int daysToReview = 30;
  static const int maxComment = 500;
  static const int maxReply = 300;

  /// From this many stars on, the friendly labels are offered.
  static const int goodFrom = 4;
}

enum ReviewTag {
  onTime('on_time', isGood: true),
  goodWork('good_work', isGood: true),
  fairPrice('fair_price', isGood: true),
  friendly('friendly', isGood: true),
  late('late', isGood: false),
  poorWork('poor_work', isGood: false),
  highPrice('high_price', isGood: false),
  unfriendly('unfriendly', isGood: false);

  const ReviewTag(this.code, {required this.isGood});

  final String code;
  final bool isGood;

  static List<ReviewTag> forStars(int stars) => values
      .where((ReviewTag tag) => tag.isGood == (stars >= ReviewRules.goodFrom))
      .toList();
}

/// Why staff removed a review.
enum RemoveReason {
  abusive('abusive'),
  privateDetails('private_details'),
  notGenuine('not_genuine'),
  notAboutWork('not_about_work'),
  other('other');

  const RemoveReason(this.code);

  final String code;
}

enum ReviewStatus {
  published,

  /// Waits for staff. Only the author sees it.
  held,
  removed,
}

/// What a customer says about finished work. It has the ID of the booking.
class Review {
  const Review({
    required this.id,
    required this.customerName,
    required this.stars,
    required this.createdAt,
    this.tags = const <ReviewTag>[],
    this.comment = '',
    this.reply,
    this.canReply = false,
    this.status = ReviewStatus.published,
    this.removeReason,
    this.editableUntil,
  });

  final String id;

  /// First name only.
  final String customerName;
  final int stars;
  final DateTime createdAt;
  final List<ReviewTag> tags;
  final String comment;

  /// The public answer of the worker.
  final String? reply;

  /// False after the one answer, also when staff removed it.
  final bool canReply;
  final ReviewStatus status;
  final RemoveReason? removeReason;
  final DateTime? editableUntil;

  bool canEditAt(DateTime now) =>
      status != ReviewStatus.removed && (editableUntil?.isAfter(now) ?? false);
}

class ReviewDraft {
  const ReviewDraft({
    required this.bookingId,
    required this.stars,
    required this.tags,
    required this.comment,
  });

  final String bookingId;
  final int stars;
  final List<ReviewTag> tags;
  final String comment;
}
