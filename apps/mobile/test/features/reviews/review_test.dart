import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/features/reviews/application/review_providers.dart';
import 'package:kaammitra_mobile/features/reviews/data/models/review_model.dart';
import 'package:kaammitra_mobile/features/reviews/domain/entities/review.dart';

import '../../helpers/fakes.dart';

Map<String, Object?> _contract(String path) =>
    jsonDecode(File('../../packages/contracts/$path').readAsStringSync())
        as Map<String, Object?>;

void main() {
  test('the rules are the same as in the backend', () {
    final Map<String, Object?> rules = _contract('review_rules.json');
    List<String> codes(int stars) =>
        ReviewTag.forStars(stars).map((ReviewTag tag) => tag.code).toList();
    expect(rules['goodTags'], codes(4));
    expect(rules['badTags'], codes(3));
    expect(rules['maxComment'], ReviewRules.maxComment);
    expect(rules['maxReply'], ReviewRules.maxReply);
    expect(rules['daysToReview'], ReviewRules.daysToReview);
    expect(
      rules['removeReasons'],
      RemoveReason.values.map((RemoveReason item) => item.code),
    );
  });

  test('a review is sent exactly like the agreed sample', () {
    expect(
      ReviewModel.payload(
        const ReviewDraft(
          bookingId: 'e_sample',
          stars: 5,
          tags: <ReviewTag>[ReviewTag.onTime, ReviewTag.fairPrice],
          comment: ' Came on time and explained the problem. ',
        ),
      ),
      _contract('samples/submit_review_request.json')['payload'],
    );
  });

  final DateTime written = DateTime(2026, 12, 20);
  final Map<String, Object?> data = <String, Object?>{
    'customerFirstName': 'Anita',
    'rating': 4,
    'tags': <Object?>['on_time', 'from_the_future'],
    'comment': null,
    'reply': null,
    'replyRemoved': false,
    'status': 'published',
    'createdAt': Timestamp.fromDate(written),
    'editableUntil': Timestamp.fromDate(written.add(const Duration(days: 2))),
  };

  test('reads a review and leaves out what it does not know', () {
    final Review review = ReviewModel.fromMap('r1', data)!;
    expect(review.stars, 4);
    expect(review.tags, <ReviewTag>[ReviewTag.onTime]);
    expect(review.comment, '');
    expect(review.canReply, isTrue);
    expect(review.canEditAt(written.add(const Duration(days: 1))), isTrue);
    expect(review.canEditAt(written.add(const Duration(days: 3))), isFalse);
    expect(
      ReviewModel.fromMap('r1', <String, Object?>{...data, 'rating': 'x'}),
      isNull,
    );
  });

  test('there is only one answer, also after staff removed it', () {
    final Review answered = ReviewModel.fromMap('r1', <String, Object?>{
      ...data,
      'reply': <String, Object?>{'text': 'Thank you'},
    })!;
    expect(answered.reply, 'Thank you');
    expect(answered.canReply, isFalse);
    expect(
      ReviewModel.fromMap('r1', <String, Object?>{
        ...data,
        'replyRemoved': true,
      })!.canReply,
      isFalse,
    );
  });

  test('loads page by page and keeps the list after an error', () async {
    final FakeReviewRepository reviews = FakeReviewRepository(<Review>[
      for (int i = 0; i < 12; i++) testReview(id: 'r$i'),
    ]);
    final ProviderContainer container = ProviderContainer(
      retry: (int count, Object error) => null,
      overrides: [reviewRepositoryProvider.overrideWithValue(reviews)],
    );
    addTearDown(container.dispose);
    final provider = reviewListProvider((workerId: 'ramesh', stars: null));
    container.listen(provider, (_, _) {});
    await container.read(provider.future);

    reviews.error = const OfflineFailure('test');
    await container.read(provider.notifier).loadMore();
    LoadedReviews loaded = container.read(provider).requireValue;
    expect(loaded.reviews, hasLength(10));
    expect(loaded.failure, isA<OfflineFailure>());

    reviews.error = null;
    await container.read(provider.notifier).loadMore();
    loaded = container.read(provider).requireValue;
    expect(loaded.reviews, hasLength(12));
    expect(loaded.next, isNull);
  });
}
