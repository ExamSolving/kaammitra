import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';

enum WorkerSort { recommended, nearest, rating, price }

class WorkerFilter {
  const WorkerFilter({
    this.isAvailable = false,
    this.isExperienced = false,
    this.isWellRated = false,
  });

  static const int experiencedYears = 5;
  static const double goodRating = 4;

  final bool isAvailable;
  final bool isExperienced;
  final bool isWellRated;

  bool get isEmpty => !isAvailable && !isExperienced && !isWellRated;

  WorkerFilter copyWith({
    bool? isAvailable,
    bool? isExperienced,
    bool? isWellRated,
  }) => WorkerFilter(
    isAvailable: isAvailable ?? this.isAvailable,
    isExperienced: isExperienced ?? this.isExperienced,
    isWellRated: isWellRated ?? this.isWellRated,
  );

  bool accepts(ListedWorker worker, DateTime now) =>
      (!isAvailable ||
          worker.availabilityAt(now) == WorkerAvailability.available) &&
      (!isExperienced || (worker.experienceYears ?? 0) >= experiencedYears) &&
      (!isWellRated ||
          (worker.rating.count > 0 && worker.rating.average >= goodRating));
}

/// Filters and sorts what is loaded. Equal workers keep the recommended order,
/// and workers without the wanted value come last.
List<ListedWorker> arrangeWorkers(
  List<ListedWorker> workers, {
  required WorkerSort sort,
  required WorkerFilter filter,
  required GeoPosition? place,
  required DateTime now,
}) {
  /// Smaller comes first.
  double keyOf(ListedWorker worker) => switch (sort) {
    WorkerSort.recommended => 0,
    WorkerSort.nearest => worker.distanceKmFrom(place) ?? double.infinity,
    WorkerSort.rating =>
      worker.rating.count == 0 ? double.infinity : -worker.rating.average,
    WorkerSort.price =>
      worker.startingPricePaise?.toDouble() ?? double.infinity,
  };

  final List<(int, ListedWorker)> found = <(int, ListedWorker)>[
    for (final (int index, ListedWorker worker) in workers.indexed)
      if (filter.accepts(worker, now)) (index, worker),
  ];
  found.sort(((int, ListedWorker) a, (int, ListedWorker) b) {
    final int order = keyOf(a.$2).compareTo(keyOf(b.$2));
    return order == 0 ? a.$1.compareTo(b.$1) : order;
  });
  return <ListedWorker>[for (final (_, ListedWorker worker) in found) worker];
}
