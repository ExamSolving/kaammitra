import 'dart:math';

/// Letters that can be typed with or without the dot below, such as ड़ and ड.
const Map<String, String> _withoutNukta = <String, String>{
  '\u0958': 'क',
  '\u0959': 'ख',
  '\u095a': 'ग',
  '\u095b': 'ज',
  '\u095c': 'ड',
  '\u095d': 'ढ',
  '\u095e': 'फ',
  '\u095f': 'य',
};

String normaliseForSearch(String text) => text
    .toLowerCase()
    .replaceAllMapped(
      RegExp('[\u0958-\u095f]'),
      (Match match) => _withoutNukta[match[0]]!,
    )
    .replaceAll('\u093c', '')
    .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true), ' ')
    .trim();

/// How well [query] fits the best of [candidates]. Lower is better; null means
/// no match. One wrong letter is forgiven in words of four letters or more.
int? matchScore(String query, Iterable<String> candidates) {
  final String wanted = normaliseForSearch(query);
  if (wanted.isEmpty) {
    return 0;
  }
  int? best;
  for (final String candidate in candidates) {
    final int? score = _score(wanted, normaliseForSearch(candidate));
    if (score != null && (best == null || score < best)) {
      best = score;
    }
  }
  return best;
}

int? _score(String wanted, String text) {
  if (text.isEmpty) {
    return null;
  }
  if (text == wanted) {
    return 0;
  }
  if (text.startsWith(wanted)) {
    return 1;
  }
  final List<String> words = text.split(' ');
  if (words.any((String word) => word.startsWith(wanted))) {
    return 2;
  }
  if (wanted.length >= 3 && text.contains(wanted)) {
    return 3;
  }
  if (wanted.length >= 4 &&
      <String>[text, ...words].any((String w) => _differsByOne(wanted, w))) {
    return 4;
  }
  return null;
}

/// True when one letter is added, missing or different.
bool _differsByOne(String a, String b) {
  if ((a.length - b.length).abs() > 1) {
    return false;
  }
  int start = 0;
  final int shorter = min(a.length, b.length);
  while (start < shorter && a[start] == b[start]) {
    start++;
  }
  int end = 0;
  while (end < shorter - start &&
      a[a.length - 1 - end] == b[b.length - 1 - end]) {
    end++;
  }
  return max(a.length, b.length) - start - end <= 1;
}

/// The matching [items], best first. Equal matches keep their order.
List<T> searchItems<T>(
  String query,
  List<T> items,
  Iterable<String> Function(T item) textOf,
) {
  final List<(int, int, T)> found = <(int, int, T)>[
    for (final (int index, T item) in items.indexed)
      if (matchScore(query, textOf(item)) case final int score)
        (score, index, item),
  ];
  found.sort(
    ((int, int, T) a, (int, int, T) b) =>
        a.$1 == b.$1 ? a.$2.compareTo(b.$2) : a.$1.compareTo(b.$1),
  );
  return <T>[for (final (_, _, T item) in found) item];
}
