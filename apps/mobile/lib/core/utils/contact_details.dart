final RegExp _phoneLike = RegExp(r'(?:[0-9०-९][\s().-]*){7,}');
final RegExp _linkLike = RegExp(
  r'@|https?:|www\.|\.com\b|\.in\b',
  caseSensitive: false,
);

/// Phone numbers and links are not allowed in free texts, because the app
/// itself decides who sees a contact. Cloud Functions check the same.
bool hasContactDetails(String text) =>
    _phoneLike.hasMatch(text) || _linkLike.hasMatch(text);
