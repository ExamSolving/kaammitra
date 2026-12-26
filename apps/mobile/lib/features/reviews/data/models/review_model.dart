import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/features/reviews/domain/entities/review.dart';

abstract final class ReviewModel {
  /// Null for a damaged record or a state that this app does not know.
  static Review? fromMap(String id, Map<String, Object?> data) {
    final Object? stars = data['rating'];
    final Object? createdAt = data['createdAt'];
    final Object? editableUntil = data['editableUntil'];
    final Object? tags = data['tags'];
    final ReviewStatus? status = ReviewStatus.values
        .asNameMap()[data['status']];
    if (stars is! num || createdAt is! Timestamp || status == null) {
      return null;
    }
    final String? reply = switch (data['reply']) {
      {'text': final String text} => text,
      _ => null,
    };
    return Review(
      id: id,
      customerName: _text(data['customerFirstName']),
      stars: stars.toInt().clamp(1, 5),
      createdAt: createdAt.toDate(),
      tags: <ReviewTag>[
        // A label from a newer app is left out.
        if (tags is List<Object?>)
          ...ReviewTag.values.where((ReviewTag tag) => tags.contains(tag.code)),
      ],
      comment: _text(data['comment']),
      reply: reply,
      canReply: reply == null && data['replyRemoved'] != true,
      status: status,
      removeReason: RemoveReason.values
          .where((RemoveReason item) => item.code == data['removeReason'])
          .firstOrNull,
      editableUntil: editableUntil is Timestamp ? editableUntil.toDate() : null,
    );
  }

  static Map<String, Object?> payload(ReviewDraft draft) => <String, Object?>{
    'bookingId': draft.bookingId,
    'rating': draft.stars,
    'tags': <String>[for (final ReviewTag tag in draft.tags) tag.code],
    'comment': draft.comment.trim(),
  };

  static String _text(Object? value) => value is String ? value : '';
}
