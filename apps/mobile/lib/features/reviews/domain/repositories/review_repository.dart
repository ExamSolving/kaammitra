import 'package:kaammitra_mobile/features/reviews/domain/entities/review.dart';

class ReviewPage {
  const ReviewPage({required this.reviews, this.next});

  final List<Review> reviews;

  /// Where the next page starts. Null on the last page.
  final Object? next;
}

/// Every method throws an `AppFailure` on error. Reading published reviews
/// also works for guests.
abstract interface class ReviewRepository {
  /// Published reviews of a worker, the newest first. With [stars], only
  /// those with exactly this rating.
  Future<ReviewPage> getPage(
    String workerId, {
    int? stars,
    Object? after,
    int pageSize,
  });

  /// The customer's own review, in any state.
  Stream<Review?> watchOwn(String id);

  /// The first version, or its one correction.
  Future<ReviewStatus> submit(ReviewDraft draft, {required String requestId});

  Future<void> reply(String id, String text);
}
