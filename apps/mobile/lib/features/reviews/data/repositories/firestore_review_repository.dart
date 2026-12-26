import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/core/firebase/backend_error_mapper.dart';
import 'package:kaammitra_mobile/features/reviews/data/models/review_model.dart';
import 'package:kaammitra_mobile/features/reviews/domain/entities/review.dart';
import 'package:kaammitra_mobile/features/reviews/domain/repositories/review_repository.dart';

typedef _Document = QueryDocumentSnapshot<Map<String, dynamic>>;

/// Reads directly, limited by the database rules. Cloud Functions make every
/// change, because a review also changes the rating of the worker.
class FirestoreReviewRepository implements ReviewRepository {
  const FirestoreReviewRepository(this._firestore, this._backend);

  final FirebaseFirestore _firestore;
  final BackendClient _backend;

  @override
  Future<ReviewPage> getPage(
    String workerId, {
    int? stars,
    Object? after,
    int pageSize = 10,
  }) async {
    Query<Map<String, dynamic>> query = _firestore
        .collection('reviews')
        .where('workerId', isEqualTo: workerId)
        .where('status', isEqualTo: ReviewStatus.published.name);
    if (stars != null) {
      query = query.where('rating', isEqualTo: stars);
    }
    query = query.orderBy('createdAt', descending: true).limit(pageSize);
    if (after is DocumentSnapshot) {
      query = query.startAfterDocument(after);
    }
    try {
      final List<_Document> documents = (await query.get()).docs;
      return ReviewPage(
        reviews: documents
            .map((_Document item) => ReviewModel.fromMap(item.id, item.data()))
            .nonNulls
            .toList(),
        next: documents.length < pageSize ? null : documents.last,
      );
    } on FirebaseException catch (error) {
      throw mapBackendError(status: error.code);
    }
  }

  @override
  Stream<Review?> watchOwn(String id) => _firestore
      .doc('reviews/$id')
      .snapshots()
      .map((DocumentSnapshot<Map<String, dynamic>> snapshot) {
        final Map<String, dynamic>? data = snapshot.data();
        return data == null ? null : ReviewModel.fromMap(id, data);
      })
      .handleError(
        (Object error) => throw error is FirebaseException
            ? mapBackendError(status: error.code)
            : error,
      );

  @override
  Future<ReviewStatus> submit(
    ReviewDraft draft, {
    required String requestId,
  }) async {
    final Map<String, Object?> result = await _backend.call(
      'submitReview',
      payload: ReviewModel.payload(draft),
      requestId: requestId,
    );
    return ReviewStatus.values.asNameMap()[result['status']] ??
        ReviewStatus.published;
  }

  @override
  Future<void> reply(String id, String text) => _backend.call(
    'replyToReview',
    payload: <String, Object?>{'reviewId': id, 'text': text.trim()},
  );
}
