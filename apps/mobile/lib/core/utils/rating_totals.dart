/// The public rating of a worker. Only the backend changes it.
class RatingTotals {
  const RatingTotals({
    this.average = 0,
    this.count = 0,
    this.byStars = const <int, int>{},
  });

  /// Reads the fields of a worker. Damaged values count as nothing.
  factory RatingTotals.fromMap(Map<String, Object?> data) {
    int whole(Object? value) => value is num ? value.toInt() : 0;
    final Object? average = data['ratingAvg'];
    final Object? breakdown = data['ratingBreakdown'];
    return RatingTotals(
      average: average is num ? average.toDouble() : 0,
      count: whole(data['ratingCount']),
      byStars: <int, int>{
        if (breakdown is Map<Object?, Object?>)
          for (int stars = 1; stars <= 5; stars++)
            stars: whole(breakdown['$stars']),
      },
    );
  }

  final double average;
  final int count;

  /// How many reviews gave 1 to 5 stars.
  final Map<int, int> byStars;
}
