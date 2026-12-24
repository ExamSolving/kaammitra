import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/features/discovery/application/discovery_providers.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/domain/repositories/discovery_repository.dart';

typedef WorkerQuery = ({String serviceId, String areaId});

class WorkerResults {
  const WorkerResults({
    required this.workers,
    required this.next,
    this.isLoadingMore = false,
    this.failure,
  });

  final List<ListedWorker> workers;
  final Object? next;
  final bool isLoadingMore;

  /// Why the last "Show more" did not work. The list stays.
  final Object? failure;

  bool get hasMore => next != null;
}

/// The loaded part of a search, page by page.
class ResultsController extends AsyncNotifier<WorkerResults> {
  ResultsController(this._query);

  /// Enough to sort fairly, and a limit for the cost of one search.
  static const int _maxLoaded = 100;

  final WorkerQuery _query;

  Future<WorkerPage> _load(Object? after) => ref
      .read(discoveryRepositoryProvider)
      .search(serviceId: _query.serviceId, areaId: _query.areaId, after: after);

  @override
  Future<WorkerResults> build() async {
    final WorkerPage page = await _load(null);
    return WorkerResults(workers: page.workers, next: page.next);
  }

  /// With [all], loads the rest: sorting only a part would be wrong.
  Future<void> loadMore({bool all = false}) async {
    final WorkerResults? start = state.value;
    if (start == null || !start.hasMore || start.isLoadingMore) {
      return;
    }
    List<ListedWorker> workers = start.workers;
    Object? next = start.next;
    Object? failure;
    state = AsyncData<WorkerResults>(
      WorkerResults(workers: workers, next: next, isLoadingMore: true),
    );
    try {
      do {
        final WorkerPage page = await _load(next);
        workers = <ListedWorker>[...workers, ...page.workers];
        next = page.next;
      } while (all && next != null && workers.length < _maxLoaded);
    } on Object catch (error) {
      failure = error;
    }
    if (ref.mounted) {
      state = AsyncData<WorkerResults>(
        WorkerResults(workers: workers, next: next, failure: failure),
      );
    }
  }
}

final resultsProvider = AsyncNotifierProvider.autoDispose
    .family<ResultsController, WorkerResults, WorkerQuery>(
      ResultsController.new,
    );
