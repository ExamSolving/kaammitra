/// Errors the rest of the app understands. The data layer converts technical
/// exceptions into one of these. [debugMessage] is for logs only and must not
/// contain phone numbers, addresses or other private data.
sealed class AppFailure implements Exception {
  const AppFailure(this.debugMessage);

  final String debugMessage;

  @override
  String toString() => '$runtimeType: $debugMessage';
}

final class OfflineFailure extends AppFailure {
  const OfflineFailure(super.debugMessage);
}

final class PermissionFailure extends AppFailure {
  const PermissionFailure(super.debugMessage);
}

final class DataFailure extends AppFailure {
  const DataFailure(super.debugMessage);
}

final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure(super.debugMessage);
}
