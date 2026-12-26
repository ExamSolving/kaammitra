import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/reviews/domain/entities/review.dart';
import 'package:kaammitra_mobile/features/reviews/domain/repositories/review_repository.dart';

final reviewRepositoryProvider = Provider<ReviewRepository>(
  (ref) => throw StateError('reviewRepositoryProvider is set in bootstrap.'),
);

const int _latest = 3;

/// A few reviews for the page of a worker.
final latestReviewsProvider = FutureProvider.autoDispose
    .family<List<Review>, String>((ref, String workerId) async {
      final ReviewPage page = await ref
          .watch(reviewRepositoryProvider)
          .getPage(workerId, pageSize: _latest);
      return page.reviews;
    });

final writtenReviewProvider = StreamProvider.autoDispose
    .family<Review?, String>((ref, String id) {
      final String? uid = ref.watch(
        currentProfileProvider.select((UserProfile? profile) => profile?.uid),
      );
      return uid == null
          ? const Stream<Review?>.empty()
          : ref.watch(reviewRepositoryProvider).watchOwn(id);
    });

/// `stars` is null for all reviews.
typedef ReviewQuery = ({String workerId, int? stars});

class LoadedReviews {
  const LoadedReviews({
    required this.reviews,
    required this.next,
    this.isLoadingMore = false,
    this.failure,
  });

  final List<Review> reviews;
  final Object? next;
  final bool isLoadingMore;

  /// Why the last "Show more" did not work. The list stays.
  final Object? failure;
}

/// The loaded part of a worker's reviews, page by page.
class ReviewListController extends AsyncNotifier<LoadedReviews> {
  ReviewListController(this._query);

  final ReviewQuery _query;

  Future<ReviewPage> _load(Object? after) => ref
      .read(reviewRepositoryProvider)
      .getPage(_query.workerId, stars: _query.stars, after: after);

  @override
  Future<LoadedReviews> build() async {
    final ReviewPage page = await _load(null);
    return LoadedReviews(reviews: page.reviews, next: page.next);
  }

  Future<void> loadMore() async {
    final LoadedReviews? start = state.value;
    if (start == null || start.next == null || start.isLoadingMore) {
      return;
    }
    state = AsyncData<LoadedReviews>(
      LoadedReviews(
        reviews: start.reviews,
        next: start.next,
        isLoadingMore: true,
      ),
    );
    LoadedReviews result;
    try {
      final ReviewPage page = await _load(start.next);
      result = LoadedReviews(
        reviews: <Review>[...start.reviews, ...page.reviews],
        next: page.next,
      );
    } on Object catch (error) {
      result = LoadedReviews(
        reviews: start.reviews,
        next: start.next,
        failure: error,
      );
    }
    if (ref.mounted) {
      state = AsyncData<LoadedReviews>(result);
    }
  }
}

final reviewListProvider = AsyncNotifierProvider.autoDispose
    .family<ReviewListController, LoadedReviews, ReviewQuery>(
      ReviewListController.new,
    );
