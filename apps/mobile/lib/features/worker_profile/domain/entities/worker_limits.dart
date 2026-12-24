/// The limits of the free pilot. The backend checks them again. A test
/// compares them with packages/contracts/worker_limits.json.
abstract final class WorkerLimits {
  static const int services = 3;
  static const int radiusKm = 20;
  static const int photos = 20;
}

final RegExp _phoneLike = RegExp(r'(?:[0-9०-९][\s().-]*){7,}');
final RegExp _linkLike = RegExp(
  r'@|https?:|www\.|\.com\b|\.in\b',
  caseSensitive: false,
);

/// Phone numbers and links are not allowed in the public text, because
/// contacts are shown only to customers who signed in.
bool hasContactDetails(String text) =>
    _phoneLike.hasMatch(text) || _linkLike.hasMatch(text);
